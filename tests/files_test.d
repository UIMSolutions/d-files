module tests.files_test;

import std.algorithm : canFind, map;
import std.array : array;
import std.exception : assertThrown;
import std.file;
import std.path : buildPath;
import std.uuid : randomUUID;
import std.zip;
import uim.dfiles.application.usecases.manage_files;
import uim.dfiles.application.usecases.preview_files;
import uim.dfiles.application.usecases.read_comics;
import uim.dfiles.domain.entities.user;
import uim.dfiles.domain.enumerations.role;
import uim.dfiles.domain.exceptions.business_exception;
import uim.dfiles.domain.types.search_filter;
import uim.dfiles.infrastructure.clients.external_tools;
import uim.dfiles.persistence.storages.comic_file_archive;
import uim.dfiles.persistence.storages.disk_file_storage;

private struct Fixture
{
    string dir;
    TenantWorkspaces workspaces;
    ManageFiles files;
    User a = User("a", "a", Role.user), b = User("b", "b", Role.user);

    string at(string path) { return buildPath(dir, "a", path); }
    ~this() { if (dir.length) rmdirRecurse(dir); }
}

private Fixture fixture()
{
    Fixture f;
    f.dir = buildPath(tempDir, "dfiles-test-" ~ randomUUID.toString);
    mkdirRecurse(f.dir);
    f.workspaces = new TenantWorkspaces(f.dir);
    f.files = new ManageFiles(f.workspaces, new ExternalTools(false));
    f.files.list(f.a, "");
    return f;
}

/// Everyday operations
unittest
{
    auto f = fixture();
    with (f.files)
    {
        create(f.a, "docs", true);
        create(f.a, "docs/x.txt", false);
        assertThrown!ConflictException(create(f.a, "docs/x.txt", false));
        assertThrown!NotFoundException(create(f.a, "none/x.txt", false));
        auto text = readText(f.a, "docs/x.txt");
        const v = saveText(f.a, "docs/x.txt", text.version_, "Grüße");
        assertThrown!ConflictException(saveText(f.a, "docs/x.txt", text.version_, "late"));
        assert(readText(f.a, "docs/x.txt").content == "Grüße" && readText(f.a, "docs/x.txt").version_ == v);

        transfer(f.a, "docs", "copy", false);
        transfer(f.a, "copy/x.txt", "y.txt", true);
        assert(list(f.a, "").map!(e => e.path).array == ["copy", "docs", "y.txt"]);
        assert(list(f.a, "copy").length == 0);
        assertThrown!ValidationException(transfer(f.a, "docs", "docs/inner", true));
        assertThrown!ConflictException(transfer(f.a, "docs", "docs", true));
        assert(list(f.b, "").length == 0);

        auto found = search(f.a, "", SearchFilter("GRÜSSE"));
        assert(found.entries.length == 0);
        found = search(f.a, "", SearchFilter("GRÜ"));
        assert(found.entries.length == 2 && !found.truncated);
        assert(search(f.a, "docs", SearchFilter("", "txt")).entries.length == 1);
        assert(info(f.a, "docs").items == 1 && info(f.a, "").dir);
        remove(f.a, "docs");
        assertThrown!NotFoundException(info(f.a, "docs"));
        assertThrown!ForbiddenException(remove(f.a, ""));
    }
}

/// Nothing leads out of the workspace
version (Posix) unittest
{
    auto f = fixture();
    write(buildPath(f.dir, "secret"), "s");
    symlink("..", f.at("up"));
    symlink("../created", f.at("dangling"));
    with (f.files)
    {
        assertThrown!ForbiddenException(list(f.a, ".."));
        assertThrown!ForbiddenException(readText(f.a, "up/secret"));
        assertThrown!ForbiddenException(create(f.a, "dangling", false));
        assertThrown!ForbiddenException(upload(f.a, "dangling"));
        assert(list(f.a, "").length == 0 && !exists(buildPath(f.dir, "created")));
    }
}

/// Saving keeps permissions and leaves neighbours alone; unfinished uploads disappear
version (Posix) unittest
{
    auto f = fixture();
    write(f.at("run.sh"), "a");
    write(f.at("run.sh.tmp"), "mine");
    setAttributes(f.at("run.sh"), 493); // 0755
    f.files.saveText(f.a, "run.sh", f.files.readText(f.a, "run.sh").version_, "b");
    assert((getAttributes(f.at("run.sh")) & 511) == 493 && readText(f.at("run.sh.tmp")) == "mine");

    auto sink = f.files.upload(f.a, "big");
    sink.put([1, 2]);
    sink.discard();
    assert(f.files.list(f.a, "").length == 2);
    sink = f.files.upload(f.a, "big");
    sink.put([1, 2]);
    sink.commit();
    sink.discard();
    assert(cast(ubyte[]) read(f.at("big")) == [1, 2]);
}

private ubyte[] zip(CompressionMethod method)
{
    auto z = new ZipArchive;
    foreach (name; ["p10.jpg", "p2.jpg", "ComicInfo.xml"])
    {
        auto m = new ArchiveMember;
        m.name = name;
        m.expandedData = cast(ubyte[]) (name ~ " data data data data").dup;
        m.compressionMethod = method;
        z.addMember(m);
    }
    return cast(ubyte[]) z.build();
}

/// Comics
unittest
{
    auto f = fixture();
    auto comics = new ReadComics(f.workspaces, new ComicFileArchive);
    foreach (method; [CompressionMethod.none, CompressionMethod.deflate])
    {
        write(f.at("c.cbz"), zip(method));
        assert(comics.pages(f.a, "c.cbz") == ["p2.jpg", "p10.jpg"]);
        assert(comics.page(f.a, "c.cbz", "p2.jpg").data == cast(const(ubyte)[]) "p2.jpg data data data data");
        assertThrown!NotFoundException(comics.page(f.a, "c.cbz", "p3.jpg"));
        assert(comics.removePage(f.a, "c.cbz", "p2.jpg") == "c.cbz");
        assert(comics.pages(f.a, "c.cbz") == ["p10.jpg"]);
        assert((new ZipArchive(read(f.at("c.cbz")))).directory.length == 2); // ComicInfo.xml stays
    }
    write(f.at("d.cbr"), zip(CompressionMethod.deflate));
    assert(comics.removePage(f.a, "d.cbr", "p2.jpg") == "d.cbz");
    assert(comics.pages(f.a, "d.cbr").length == 2);
}

/// Damaged archives are refused, whatever they claim
unittest
{
    auto f = fixture();
    auto comics = new ReadComics(f.workspaces, new ComicFileArchive);
    const good = zip(CompressionMethod.deflate);
    foreach (i; 2 .. good.length)
    {
        auto bad = good.dup;
        bad[i] ^= 0xFF;
        write(f.at("bad.cbz"), bad);
        try foreach (name; comics.pages(f.a, "bad.cbz")) comics.page(f.a, "bad.cbz", name);
        catch (BusinessException) {}
        write(f.at("bad.cbz"), good[0 .. i]);
        assertThrown!UnsupportedException(comics.pages(f.a, "bad.cbz"));
    }
}

/// A name that is not UTF-8
unittest
{
    auto f = fixture();
    auto data = zip(CompressionMethod.none);
    foreach (i; 0 .. data.length - 6) if (data[i .. i + 6] == cast(const(ubyte)[]) "p2.jpg") data[i + 1] = 0xE9;
    write(f.at("old.cbz"), data);
    auto comics = new ReadComics(f.workspaces, new ComicFileArchive);
    assert(comics.pages(f.a, "old.cbz") == ["p10.jpg", "pé.jpg"]);
}

/// Previews
unittest
{
    auto f = fixture();
    auto previews = new PreviewFiles(f.workspaces, new ExternalTools(false));
    write(f.at("a.md"), "# Hi\n<script>x</script>");
    const html = cast(string) previews.preview(f.a, "a.md").data;
    assert(html.canFind("<h1") && !html.canFind("<script>"));
    write(f.at("a.docx"), "x");
    assertThrown!ToolException(previews.preview(f.a, "a.docx"));
    write(f.at("a.bin"), "x");
    assert(previews.preview(f.a, "a.bin").type == "");
    write(f.at("a.HTML"), "x");
    assert(previews.preview(f.a, "a.HTML").file.length);
}
