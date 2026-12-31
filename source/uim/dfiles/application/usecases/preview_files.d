module uim.dfiles.application.usecases.preview_files;

import std.algorithm : canFind;
import std.path : extension;
import std.uni : toLower;
import uim.dfiles.application.dtos.file_dtos;
import uim.dfiles.application.usecases.manage_files;
import uim.dfiles.domain.entities.user;
import uim.dfiles.domain.exceptions.business_exception;
import uim.dfiles.ports.gateways.document_tools;
import uim.dfiles.ports.storages.file_storage;
import uim.dfiles.ports.usecases.files_usecase;

final class PreviewFiles : PreviewUseCase
{
    private static immutable office = [".doc", ".docx", ".docm", ".odt", ".rtf", ".xls", ".xlsx", ".xlsm",
        ".ods", ".ppt", ".pptx", ".odp", ".vsd", ".vsdx"];
    private static immutable plain = [".txt", ".log", ".csv", ".json", ".yaml", ".yml", ".d", ".xml", ".sdl",
        ".ini", ".toml"];
    private static immutable string[string] direct;

    shared static this()
    {
        direct = [".pdf": "application/pdf", ".png": "image/png", ".jpg": "image/jpeg", ".jpeg": "image/jpeg",
            ".gif": "image/gif", ".webp": "image/webp", ".svg": "image/svg+xml",
            ".html": "text/html; charset=utf-8", ".htm": "text/html; charset=utf-8"];
    }

    private Workspaces workspaces;
    private DocumentTools tools;

    this(Workspaces workspaces, DocumentTools tools)
    {
        this.workspaces = workspaces;
        this.tools = tools;
    }

    Preview preview(User user, string path)
    {
        auto files = workspaces.of(user);
        const entry = ManageFiles.file(files, path, ulong.max);
        const local = files.localPath(entry.path), type = entry.path.extension.toLower;

        const(ubyte)[] content(ulong limit)
        {
            if (entry.size > limit) throw new UnsupportedException;
            return files.read(entry.path);
        }

        if (office.canFind(type)) return Preview("application/pdf", tools.officeToPdf(local));
        if (plain.canFind(type)) return Preview("text/plain; charset=utf-8", null, local);
        if (auto known = type in direct) return Preview(*known, null, local);
        switch (type)
        {
            case ".db", ".sqlite", ".sqlite3":
                return Preview("text/html; charset=utf-8", cast(const(ubyte)[]) tools.sqliteToHtml(local));
            case ".md":
                return Preview("text/html; charset=utf-8",
                    cast(const(ubyte)[]) tools.markdownToHtml((cast(const(char)[]) content(2_000_000)).idup));
            case ".puml", ".plantuml":
                return Preview("image/svg+xml", tools.plantumlToSvg(content(200_000)));
            default:
                return Preview("", null, local);
        }
    }
}
