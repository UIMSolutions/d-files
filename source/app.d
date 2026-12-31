import std; import vibe.vibe;
import users, files, archive, preview;

__gshared bool desktop;
__gshared string desktopRoot;
__gshared ushort port = 8080;

User current(HTTPServerRequest req) {
    if (desktop) return User("local", "local", "user");
    if (req.session) {
        auto f = accounts.find!(u => u.name == req.session.get!string("user"));
        if (!f.empty) return f.front;
    }
    throw new vibe.http.common.HTTPStatusException(401);
}
string rootOf(User u) {
    if (desktop) return desktopRoot;
    auto r = buildNormalizedPath(absolutePath("data/tenants/" ~ u.tenant));
    mkdirRecurse(r);
    return r;
}
string resolve(User u, string rel) {
    auto p = safePath(rootOf(u), rel);
    enforceHTTP(p !is null, HTTPStatus.forbidden);
    return p;
}
void guard(HTTPServerRequest req, HTTPServerResponse res) {
    res.headers["X-Content-Type-Options"] = "nosniff";
    if (desktop) // Schutz vor DNS-Rebinding
        enforceHTTP(req.host == "127.0.0.1:%s".format(port) || req.host == "localhost:%s".format(port), HTTPStatus.forbidden);
    auto origin = req.headers.get("Origin", "");
    if (req.method != HTTPMethod.GET && origin.length) // CSRF
        enforceHTTP(origin.endsWith("://" ~ req.host), HTTPStatus.forbidden);
}
void me(HTTPServerRequest req, HTTPServerResponse res) {
    auto u = current(req);
    res.writeJsonBody(["name": Json(u.name), "role": Json(u.role), "desktop": Json(desktop)]);
}
void health(HTTPServerRequest req, HTTPServerResponse res) {
    res.writeJsonBody(["status": Json("ok"), "mode": Json(desktop ? "desktop" : "server")]);
}
void login(HTTPServerRequest req, HTTPServerResponse res) {
    auto name = req.json["name"].get!string, pw = req.json["password"].get!string;
    auto f = accounts.find!(u => u.name == name);
    sleep(500.msecs); // bremst Passwortraten
    enforceHTTP(!desktop && pw.length && !f.empty && verifyPassword(pw, f.front.salt, f.front.hash), HTTPStatus.unauthorized);
    res.startSession().set("user", name);
    res.writeBody("ok");
}
void logout(HTTPServerRequest req, HTTPServerResponse res) {
    if (req.session) res.terminateSession();
    res.writeBody("ok");
}
void ls(HTTPServerRequest req, HTTPServerResponse res) {
    auto u = current(req);
    res.writeJsonBody(list(rootOf(u), resolve(u, req.query.get("path", ""))));
}
void find_(HTTPServerRequest req, HTTPServerResponse res) {
    auto u = current(req);
    T num(T)(string k, T def) { try return req.query.get(k, "").to!T; catch (Exception) return def; }
    files.Filter f = files.Filter(req.query.get("text", "").toLower, req.query.get("type", "").stripLeft("."),
        num("minKB", 0UL), num("maxKB", 0UL), num("minDays", 0L), num("maxDays", long.max));
    Entry[] found;
    search(rootOf(u), resolve(u, req.query.get("path", "")), f, found);
    res.writeJsonBody(found);
}
void info(HTTPServerRequest req, HTTPServerResponse res) {
    auto rel = req.query.get("path", "");
    auto p = resolve(current(req), rel);
    enforceHTTP(p.exists, HTTPStatus.notFound);
    auto e = DirEntry(p);
    string perms;
    version (Posix) perms = format("%03o", e.attributes & 511);
    long items = -1;
    if (e.isDir) try items = dirEntries(p, SpanMode.shallow, false).walkLength; catch (Exception) {}
    res.writeJsonBody(["name": Json(baseName(rel)), "path": Json("/" ~ rel),
        "type": Json(e.isDir ? "📁" : p.extension), "size": Json(e.isDir ? -1L : cast(long) e.size),
        "modified": Json(e.timeLastModified.toISOExtString), "items": Json(items), "perms": Json(perms)]);
}
void view(HTTPServerRequest req, HTTPServerResponse res) {
    auto p = resolve(current(req), req.query.get("path", ""));
    enforceHTTP(p.exists && p.isFile, HTTPStatus.notFound);
    auto ext = p.extension.toLower;
    if (officeExt.canFind(ext)) {
        // im Server-Modus nur nach bewusster Freigabe, siehe README
        enforceHTTP(desktop || environment.get("OFFICE_PREVIEW") == "1", HTTPStatus.forbidden);
        res.writeBody(officePdf(p), "application/pdf");
        return;
    }
    if (ext != ".pdf") res.headers["Content-Security-Policy"] = "sandbox"; // keine Skripte
    if (sqliteExt.canFind(ext)) {
        res.writeBody(sqliteHtml(p), "text/html; charset=utf-8");
    } else if (ext == ".md") {
        res.writeBody("<meta charset=utf-8>" ~ filterMarkdown(readText(p),
            MarkdownFlags.backtickCodeBlocks | MarkdownFlags.noInlineHtml), "text/html; charset=utf-8");
    } else if ([".txt", ".log", ".csv", ".json", ".yaml", ".yml", ".d", ".xml", ".sdl", ".puml", ".plantuml", ".ini", ".toml"].canFind(ext)) {
        res.writeBody(cast(ubyte[]) std.file.read(p), "text/plain; charset=utf-8");
    } else {
        if (![".pdf", ".png", ".jpg", ".jpeg", ".gif", ".webp", ".svg", ".html", ".htm"].canFind(ext))
            res.headers["Content-Disposition"] = "attachment";
        sendFile(req, res, NativePath(p));
    }
}
void upload(HTTPServerRequest req, HTTPServerResponse res) {
    auto u = current(req);
    auto f = "file" in req.files;
    enforceHTTP(f !is null, HTTPStatus.badRequest);
    auto target = resolve(u, buildPath(req.query.get("path", ""), baseName(f.filename.name)));
    enforceHTTP(!target.exists, HTTPStatus.conflict);
    auto tmp = target ~ ".upload-" ~ randomUUID().toString;
    scope (exit) if (tmp.exists) std.file.remove(tmp);
    std.file.copy(f.tempPath.toNativeString(), tmp);
    std.file.rename(tmp, target);
    res.writeBody("ok");
}
/// Vorhandener Eintrag, niemals die Wurzel selbst.
string existing(User u, string rel) {
    auto p = resolve(u, rel);
    enforceHTTP(p != rootOf(u), HTTPStatus.forbidden);
    enforceHTTP(p.exists, HTTPStatus.notFound);
    return p;
}
/// Neues Ziel: Elternordner vorhanden, Name noch frei.
string fresh(User u, string rel) {
    auto p = resolve(u, rel);
    enforceHTTP(!p.exists, HTTPStatus.conflict);
    enforceHTTP(p.dirName.exists && p.dirName.isDir, HTTPStatus.notFound);
    return p;
}
void create(HTTPServerRequest req, HTTPServerResponse res) {
    auto u = current(req);
    auto p = fresh(u, req.query.get("path", ""));
    if (req.query.get("dir", "") == "true") std.file.mkdir(p);
    else std.file.write(p, "");
    res.writeBody("ok");
}
void remove_(HTTPServerRequest req, HTTPServerResponse res) {
    auto p = existing(current(req), req.query.get("path", ""));
    if (p.isDir) rmdirRecurse(p); else std.file.remove(p);
    res.writeBody("ok");
}
/// Kopieren oder (move=true) verschieben.
void transfer(HTTPServerRequest req, HTTPServerResponse res) {
    auto u = current(req);
    auto from = existing(u, req.query.get("from", ""));
    auto to_ = fresh(u, req.query.get("to", ""));
    enforceHTTP(!to_.startsWith(from ~ dirSeparator), HTTPStatus.badRequest); // nicht in sich selbst
    if (req.query.get("move", "") == "true") std.file.rename(from, to_);
    else if (from.isFile) std.file.copy(from, to_);
    else {
        auto items = dirEntries(from, SpanMode.breadth, false).array; // Eltern vor Kindern
        std.file.mkdir(to_);
        foreach (e; items) {
            if (e.isSymlink) continue;
            auto target = buildPath(to_, relativePath(e.name, from));
            if (e.isDir) mkdirRecurse(target); else std.file.copy(e.name, target);
        }
    }
    res.writeBody("ok");
}
User admin(HTTPServerRequest req) {
    auto u = current(req);
    enforceHTTP(!desktop && u.role != "user", HTTPStatus.forbidden);
    return u;
}
void userList(HTTPServerRequest req, HTTPServerResponse res) {
    auto a = admin(req);
    res.writeJsonBody(accounts.filter!(u => a.role == "root" || u.tenant == a.tenant)
        .map!(u => ["name": u.name, "tenant": u.tenant, "role": u.role]).array);
}
void userAdd(HTTPServerRequest req, HTTPServerResponse res) {
    auto a = admin(req);
    auto j = req.json;
    auto name = j["name"].get!string, pw = j["password"].get!string, role = j["role"].get!string;
    auto tenant = a.role == "root" ? j["tenant"].get!string : a.tenant; // Mandant nie vom Client vertrauen
    enforceHTTP(validName(name) && validName(tenant) && pw.length >= 12 && (role == "user" || role == "admin"),
        HTTPStatus.badRequest);
    enforceHTTP(!accounts.canFind!(u => u.name == name), HTTPStatus.conflict);
    addUser(name, pw, tenant, role);
    res.writeBody("ok");
}
void userDel(HTTPServerRequest req, HTTPServerResponse res) {
    auto a = admin(req);
    auto name = req.query.get("name", "");
    accounts = accounts.filter!(u => !(u.name == name && u.role != "root"
        && (a.role == "root" || u.tenant == a.tenant))).array;
    save();
    res.writeBody("ok");
}

void textGet(HTTPServerRequest req, HTTPServerResponse res) {
    auto p = existing(current(req), req.query.get("path", ""));
    enforceHTTP(p.isFile && p.getSize < 2_000_000, HTTPStatus.unsupportedMediaType);
    string content;
    try content = readText(p); catch (Exception) throw new vibe.http.common.HTTPStatusException(415);
    res.writeJsonBody(["content": content, "version": p.timeLastModified.stdTime.to!string]);
}
void textSave(HTTPServerRequest req, HTTPServerResponse res) {
    auto p = existing(current(req), req.json["path"].get!string);
    enforceHTTP(p.isFile, HTTPStatus.badRequest);
    // nicht überschreiben, wenn inzwischen jemand anderes gespeichert hat
    enforceHTTP(req.json["version"].get!string == p.timeLastModified.stdTime.to!string, HTTPStatus.conflict);
    auto tmp = p ~ ".tmp";
    std.file.write(tmp, req.json["content"].get!string);
    std.file.rename(tmp, p);
    res.writeJsonBody(["version": p.timeLastModified.stdTime.to!string]);
}
void puml(HTTPServerRequest req, HTTPServerResponse res) {
    auto p = existing(current(req), req.query.get("path", ""));
    enforceHTTP(p.isFile && p.getSize < 200_000, HTTPStatus.unsupportedMediaType);
    // SANDBOX verhindert !include von Dateien anderer Mandanten
    auto pipes = std.process.pipeProcess(["plantuml", "-tsvg", "-pipe"], std.process.Redirect.stdin | std.process.Redirect.stdout,
        ["PLANTUML_SECURITY_PROFILE": "SANDBOX"]);
    pipes.stdin.rawWrite(std.file.read(p));
    pipes.stdin.close();
    auto svg = pipes.stdout.byChunk(4096).map!(c => c.dup).join;
    auto status = std.process.wait(pipes.pid);
    enforceHTTP(status == 0, HTTPStatus.badGateway);
    res.headers["Content-Security-Policy"] = "sandbox";
    res.writeBody(cast(ubyte[]) svg, "image/svg+xml");
}
void comicPages(HTTPServerRequest req, HTTPServerResponse res) {
    res.writeJsonBody(pages(existing(current(req), req.query.get("path", ""))));
}
void comicPage(HTTPServerRequest req, HTTPServerResponse res) {
    auto p = existing(current(req), req.query.get("path", ""));
    auto name = req.query.get("name", "");
    enforceHTTP(pages(p).canFind(name), HTTPStatus.notFound);
    res.writeBody(page(p, name), imageTypes[name.extension.toLower]);
}
void comicDrop(HTTPServerRequest req, HTTPServerResponse res) {
    auto u = current(req);
    auto rel = req.query.get("path", "");
    auto p = existing(u, rel);
    auto outRel = rel.setExtension(".cbz");
    // CBR bleibt erhalten; es entsteht eine neue CBZ
    auto target = p.extension.toLower == ".cbz" ? p : fresh(u, outRel);
    withoutPage(p, req.query.get("name", ""), target);
    res.writeJsonBody(["path": target == p ? rel : outRel]);
}
void main(string[] args) {
    string mode = "desktop", root = environment.get("HOME", environment.get("USERPROFILE", "."));
    getopt(args, "mode", &mode, "root", &root, "port", &port);
    enforce(mode == "desktop" || mode == "server", "--mode=desktop|server");
    desktop = mode == "desktop";
    desktopRoot = buildNormalizedPath(absolutePath(root));
    if (!desktop) initUsers();

    auto s = new HTTPServerSettings;
    s.port = port;
    s.bindAddresses = [desktop ? "127.0.0.1" : environment.get("BIND", "127.0.0.1")];
    s.sessionStore = new MemorySessionStore;
    s.maxRequestSize = 100 * 1024 * 1024;

    auto r = new URLRouter;
    r.any("*", &guard);
    r.get("/api/health", &health);
    r.get("/api/me", &me); r.post("/api/login", &login); r.post("/api/logout", &logout);
    r.get("/api/list", &ls); r.get("/api/search", &find_); r.get("/api/view", &view); r.get("/api/meta", &info);
    r.get("/api/text", &textGet); r.post("/api/text", &textSave); r.get("/api/puml", &puml);
    r.get("/api/pages", &comicPages); r.get("/api/page", &comicPage); r.post("/api/droppage", &comicDrop);
    r.post("/api/upload", &upload); r.post("/api/delete", &remove_);
    r.post("/api/create", &create); r.post("/api/transfer", &transfer);
    r.get("/api/users", &userList); r.post("/api/users", &userAdd); r.post("/api/userdel", &userDel);
    r.get("*", serveStaticFiles("public/"));
    listenHTTP(s, r);
    if (desktop) browse("http://127.0.0.1:%s/".format(port));
    runEventLoop();
}
