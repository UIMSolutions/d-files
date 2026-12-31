module uim.dfiles.infrastructure.clients.external_tools;

import std.array : appender, replace;
import std.file : exists, mkdir, read, rmdirRecurse, setAttributes, tempDir, write;
import std.path : baseName, buildPath, setExtension;
import std.process : Config, execute, ProcessException;
import std.string : splitLines, startsWith;
import std.uuid : randomUUID;
import vibe.textfilter.markdown : filterMarkdown, MarkdownFlags;
import uim.dfiles.domain.exceptions.business_exception;
import uim.dfiles.ports.gateways.document_tools;

/// LibreOffice, sqlite3, PlantUML and pdftotext. Each is optional and has a time limit.
final class ExternalTools : DocumentTools
{
    private bool office;

    /// `office`: see the README before allowing it on a server.
    this(bool office) { this.office = office; }

    const(ubyte)[] officeToPdf(string file)
    {
        if (!office) throw new ToolException;
        return inScratch((string dir) {
            // Its own profile, so parallel conversions do not disturb each other
            const uri = dir.replace("\\", "/");
            run("90", ["soffice", "-env:UserInstallation=file://" ~ (uri.startsWith("/") ? "" : "/") ~ uri ~ "/profile",
                "--headless", "--norestore", "--convert-to", "pdf", "--outdir", dir, file]);
            const pdf = buildPath(dir, file.baseName.setExtension(".pdf"));
            if (!pdf.exists) throw new ToolException;
            return cast(const(ubyte)[]) read(pdf);
        });
    }

    const(ubyte)[] plantumlToSvg(const(ubyte)[] source)
    {
        return inScratch((string dir) {
            const input = buildPath(dir, "diagram.puml");
            write(input, source);
            // SANDBOX: a diagram cannot include other files or addresses
            run("30", ["plantuml", "-tsvg", "-o", dir, input], ["PLANTUML_SECURITY_PROFILE": "SANDBOX"]);
            foreach (e; imported!"std.file".dirEntries(dir, "*.svg", imported!"std.file".SpanMode.shallow))
                return cast(const(ubyte)[]) read(e.name);
            throw new ToolException;
        });
    }

    string markdownToHtml(string source)
    {
        return "<!doctype html><meta charset=utf-8>"
            ~ filterMarkdown(source, MarkdownFlags.backtickCodeBlocks | MarkdownFlags.noInlineHtml);
    }

    string pdfText(string file) { return run("20", ["pdftotext", file, "-"]); }

    /// The first 100 rows of the first 50 tables.
    string sqliteToHtml(string file)
    {
        auto html = appender!string("<!doctype html><meta charset=utf-8><style>body{font-family:sans-serif}"
            ~ "td,th{border:1px solid #bbb;padding:2px 6px}table{border-collapse:collapse}</style>");
        foreach (table; query(file, "-list", "select name from sqlite_master where type in ('table','view') "
            ~ "order by name limit 50").splitLines)
        {
            const literal = "'" ~ table.replace("'", "''") ~ "'", name = `"` ~ table.replace(`"`, `""`) ~ `"`;
            html ~= "<h3>" ~ escape(table) ~ "</h3><table><tr>";
            foreach (column; query(file, "-list", "select name from pragma_table_info(" ~ literal ~ ")").splitLines)
                html ~= "<th>" ~ escape(column) ~ "</th>";
            html ~= "</tr>" ~ query(file, "-html", "select * from " ~ name ~ " limit 100") ~ "</table>";
        }
        return html.data;
    }

    private static string query(string file, string mode, string sql)
    {
        // -readonly and -safe: no changes, no ATTACH, no access to other files
        return run("10", ["sqlite3", "-readonly", "-safe", "-batch", "-noheader", mode, file, sql]);
    }

    private static string escape(string s)
    {
        return s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;");
    }

    private static string run(string seconds, string[] command, string[string] environment = null)
    {
        version (linux) command = ["timeout", seconds] ~ command;
        try
        {
            const r = execute(command, environment, Config.stderrPassThrough, 50_000_000);
            if (r.status != 0) throw new ToolException;
            return r.output;
        }
        catch (ProcessException) throw new ToolException;
    }

    private static T inScratch(T)(T delegate(string) work)
    {
        const dir = buildPath(tempDir, "dfiles-" ~ randomUUID.toString);
        mkdir(dir);
        version (Posix) setAttributes(dir, 448); // 0700: other users share the temporary directory
        scope (exit) rmdirRecurse(dir);
        return work(dir);
    }
}
