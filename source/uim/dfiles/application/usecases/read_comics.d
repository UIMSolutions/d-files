module uim.dfiles.application.usecases.read_comics;

import std.algorithm : canFind;
import std.path : extension, setExtension;
import std.uni : sicmp;
import uim.dfiles.application.dtos.file_dtos;
import uim.dfiles.application.usecases.manage_files;
import uim.dfiles.domain.entities.user;
import uim.dfiles.domain.exceptions.business_exception;
import uim.dfiles.domain.services.comic_pages;
import uim.dfiles.ports.storages.comic_archive;
import uim.dfiles.ports.storages.file_storage;
import uim.dfiles.ports.usecases.files_usecase;

final class ReadComics : ComicsUseCase
{
    private Workspaces workspaces;
    private ComicArchive archive;

    this(Workspaces workspaces, ComicArchive archive)
    {
        this.workspaces = workspaces;
        this.archive = archive;
    }

    string[] pages(User user, string path) { return comicPages(archive.names(local(user, path))); }

    Preview page(User user, string path, string name)
    {
        const type = imageType(name);
        if (type is null) throw new NotFoundException;
        return Preview(type, archive.read(local(user, path), name));
    }

    string removePage(User user, string path, string name)
    {
        auto files = workspaces.of(user);
        const source = ManageFiles.file(files, path, ulong.max).path;
        const target = sicmp(source.extension, ".cbz") == 0
            ? source : ManageFiles.vacant(files, source.setExtension(".cbz"));
        const file = files.localPath(source);
        if (imageType(name) is null || !archive.names(file).canFind(name)) throw new NotFoundException;
        files.write(target, archive.without(file, name));
        return target;
    }

    private string local(User user, string path)
    {
        auto files = workspaces.of(user);
        return files.localPath(ManageFiles.file(files, path, ulong.max).path);
    }
}
