module uim.dfiles.presentation.rest.files_api;

import std.algorithm : canFind, startsWith;
import std.conv : ConvException, to;
import std.path : baseName;
import std.string : stripLeft;
import std.uri : encodeComponent;
import vibe.core.path : NativePath;
import vibe.http.common : enforceHTTP;
import vibe.http.fileserver : HTTPFileServerOption, HTTPFileServerSettings, sendFile;
import vibe.http.router : URLRouter;
import vibe.http.server;
import vibe.http.status : HTTPStatus;
import uim.dfiles.application.dtos.file_dtos;
import uim.dfiles.domain.exceptions.business_exception;
import uim.dfiles.domain.types.caller;
import uim.dfiles.domain.types.search_filter;
import uim.dfiles.ports.services.background;
import uim.dfiles.ports.usecases.files_usecase;
import uim.dfiles.presentation.http.access;

/// Files, previews and comics of the caller's workspace.
final class FilesApi
{
    private FilesUseCase files;
    private PreviewUseCase previews;
    private ComicsUseCase comics;
    private Background background;

    this(FilesUseCase files, PreviewUseCase previews, ComicsUseCase comics, Background background)
    {
        this.files = files;
        this.previews = previews;
        this.comics = comics;
        this.background = background;
    }

    void register(URLRouter router, Access access)
    {
        router.get("/api/v1/files", access.secured(&list));
        router.post("/api/v1/files", access.secured(&create));
        router.delete_("/api/v1/files", access.secured(&remove));
        router.get("/api/v1/files/search", access.secured(&search));
        router.get("/api/v1/files/info", access.secured(&info));
        router.post("/api/v1/files/transfer", access.secured(&transfer));
        router.get("/api/v1/files/content", access.secured(&download));
        router.put("/api/v1/files/content", access.secured(&upload));
        router.get("/api/v1/files/text", access.secured(&readText));
        router.put("/api/v1/files/text", access.secured(&saveText));
        router.get("/api/v1/files/preview", access.secured(&preview));
        router.get("/api/v1/comics/pages", access.secured(&pages));
        router.get("/api/v1/comics/page", access.secured(&page));
        router.delete_("/api/v1/comics/page", access.secured(&removePage));
    }

    private void list(HTTPServerRequest req, HTTPServerResponse res, Caller caller)
    {
        res.writeJsonBody(background.compute(() => files.list(caller.user, path(req))));
    }

    private void search(HTTPServerRequest req, HTTPServerResponse res, Caller caller)
    {
        T number(T)(string key, T missing)
        {
            const value = req.query.get(key, "");
            if (!value.length) return missing;
            try return value.to!T;
            catch (ConvException) throw new ValidationException;
        }

        const filter = SearchFilter(req.query.get("text", ""), req.query.get("type", "").stripLeft("."),
            number("minKB", 0UL), number("maxKB", 0UL), number("minDays", 0L), number("maxDays", long.max));
        res.writeJsonBody(background.compute(() => files.search(caller.user, path(req), filter)));
    }

    private void info(HTTPServerRequest req, HTTPServerResponse res, Caller caller)
    {
        res.writeJsonBody(background.compute(() => files.info(caller.user, path(req))));
    }

    private void create(HTTPServerRequest req, HTTPServerResponse res, Caller caller)
    {
        auto data = jsonBody(req);
        files.create(caller.user, data.text("path"), data.flag("dir"));
        res.writeJsonBody(["ok": true], HTTPStatus.created);
    }

    private void remove(HTTPServerRequest req, HTTPServerResponse res, Caller caller)
    {
        background.run({ files.remove(caller.user, path(req)); });
        res.writeJsonBody(["ok": true]);
    }

    private void transfer(HTTPServerRequest req, HTTPServerResponse res, Caller caller)
    {
        auto data = jsonBody(req);
        const from = data.text("from"), to = data.text("to"), move = data.flag("move");
        background.run({ files.transfer(caller.user, from, to, move); });
        res.writeJsonBody(["ok": true]);
    }

    private void download(HTTPServerRequest req, HTTPServerResponse res, Caller caller)
    {
        sendAttachment(req, res, files.download(caller.user, path(req)));
    }

    /// The body is the content of the file, so uploads need neither memory nor a second copy.
    private void upload(HTTPServerRequest req, HTTPServerResponse res, Caller caller)
    {
        auto sink = files.upload(caller.user, path(req));
        scope (exit) sink.discard();
        auto buffer = new ubyte[64 * 1024];
        while (!req.bodyReader.empty)
        {
            const available = req.bodyReader.leastSize;
            auto part = buffer[0 .. available < buffer.length ? cast(size_t) available : $];
            req.bodyReader.read(part);
            sink.put(part);
        }
        sink.commit();
        res.writeJsonBody(["ok": true], HTTPStatus.created);
    }

    private void readText(HTTPServerRequest req, HTTPServerResponse res, Caller caller)
    {
        const text = background.compute(() => files.readText(caller.user, path(req)));
        res.writeJsonBody(["content": text.content, "version": text.version_]);
    }

    private void saveText(HTTPServerRequest req, HTTPServerResponse res, Caller caller)
    {
        auto data = jsonBody(req);
        // A missing content must not empty the file
        enforceHTTP(data["content"].type == data.Type.string, HTTPStatus.badRequest);
        res.writeJsonBody(["version": files.saveText(caller.user, data.text("path"), data.text("version"),
            data.text("content"))]);
    }

    private void preview(HTTPServerRequest req, HTTPServerResponse res, Caller caller)
    {
        // The page shows previews in a frame and must be able to read an error there
        res.headers["Content-Security-Policy"] = "default-src 'none'; frame-ancestors 'self'";
        send(req, res, background.compute(() => previews.preview(caller.user, path(req))));
    }

    private void pages(HTTPServerRequest req, HTTPServerResponse res, Caller caller)
    {
        res.writeJsonBody(background.compute(() => comics.pages(caller.user, path(req))));
    }

    private void page(HTTPServerRequest req, HTTPServerResponse res, Caller caller)
    {
        const name = req.query.get("name", "");
        send(req, res, background.compute(() => comics.page(caller.user, path(req), name)));
    }

    private void removePage(HTTPServerRequest req, HTTPServerResponse res, Caller caller)
    {
        const name = req.query.get("name", "");
        res.writeJsonBody(["path": background.compute(() => comics.removePage(caller.user, path(req), name))]);
    }

    private static string path(HTTPServerRequest req) { return req.query.get("path", ""); }

    private static void send(HTTPServerRequest req, HTTPServerResponse res, const Preview preview)
    {
        if (!preview.type.length)
        {
            sendAttachment(req, res, preview.file);
            return;
        }
        // The file may come from someone else: no scripts, no requests, no access to this site.
        // Browsers refuse to show a PDF in a sandbox, and their viewers isolate it themselves.
        res.headers["Content-Security-Policy"] = preview.type.startsWith("application/pdf")
            ? "frame-ancestors 'self'"
            : "sandbox; default-src 'none'; img-src 'self' data:; style-src 'unsafe-inline'; frame-ancestors 'self'";
        if (preview.file.length)
        {
            res.headers["Content-Type"] = preview.type;
            sendLocal(req, res, preview.file);
        }
        else res.writeBody(preview.data, preview.type);
    }

    private static void sendAttachment(HTTPServerRequest req, HTTPServerResponse res, string file)
    {
        res.headers["Content-Type"] = "application/octet-stream";
        res.headers["Content-Disposition"] = "attachment; filename*=UTF-8''" ~ encodeComponent(file.baseName);
        sendLocal(req, res, file);
    }

    private static void sendLocal(HTTPServerRequest req, HTTPServerResponse res, string file)
    {
        auto settings = new HTTPFileServerSettings;
        settings.cacheControl = "no-store";
        settings.options = HTTPFileServerOption.failIfNotFound;
        sendFile(req, res, NativePath(file), settings);
    }
}
