/// Vorschau für Office/Visio (LibreOffice -> PDF) und SQLite (sqlite3 -> HTML).
module preview;
import std;

immutable officeExt = [".doc", ".docx", ".docm", ".odt", ".rtf", ".xls", ".xlsx", ".xlsm", ".ods",
    ".ppt", ".pptx", ".odp", ".vsd", ".vsdx"];
immutable sqliteExt = [".db", ".sqlite", ".sqlite3"];

ubyte[] officePdf(string file) {
    enforce(getSize(file) < 100_000_000, "Datei zu groß");
    auto dir = buildPath(tempDir, "dm-" ~ randomUUID().toString);
    mkdirRecurse(dir);
    scope (exit) rmdirRecurse(dir);
    // eigenes Profil je Aufruf, damit parallele Konvertierungen sich nicht stören
    auto uri = dir.replace("\\", "/");
    auto cmd = ["soffice", "-env:UserInstallation=file://" ~ (uri.startsWith("/") ? "" : "/") ~ uri ~ "/profile",
        "--headless", "--norestore", "--convert-to", "pdf", "--outdir", dir, file];
    version (linux) cmd = ["timeout", "90"] ~ cmd;
    auto r = execute(cmd);
    auto pdf = buildPath(dir, file.baseName.setExtension(".pdf"));
    enforce(r.status == 0 && pdf.exists, "Konvertierung fehlgeschlagen");
    return cast(ubyte[]) std.file.read(pdf);
}

private string query(string db, string mode, string sql) {
    // -readonly und -safe: keine Änderungen, kein ATTACH, kein Dateizugriff
    auto r = execute(["sqlite3", "-readonly", "-safe", "-batch", "-noheader", mode, db, sql]);
    enforce(r.status == 0, "SQLite-Datei nicht lesbar");
    return r.output;
}
private string esc(string s) {
    return s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;");
}
string sqliteHtml(string db) {
    auto tables = query(db, "-list",
        "select name from sqlite_master where type in ('table','view') order by name limit 50").splitLines;
    auto html = appender!string("<meta charset=utf-8><style>body{font-family:sans-serif}" ~
        "td,th{border:1px solid #bbb;padding:2px 6px}table{border-collapse:collapse}</style>");
    foreach (t; tables) {
        auto id = `"` ~ t.replace(`"`, `""`) ~ `"`;
        auto lit = `'` ~ t.replace(`'`, `''`) ~ `'`;
        auto cols = query(db, "-list", "select name from pragma_table_info(" ~ lit ~ ")").splitLines;
        html ~= "<h3>" ~ esc(t) ~ "</h3><table><tr>";
        foreach (c; cols) html ~= "<th>" ~ esc(c) ~ "</th>";
        html ~= "</tr>" ~ query(db, "-html", "select * from " ~ id ~ " limit 100") ~ "</table>";
    }
    return html.data;
}
