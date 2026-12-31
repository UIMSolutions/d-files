module uim.dfiles.persistence.storages.disk_file_storage;

import std.algorithm : splitter;
import std.array : array;
import std.file;
import std.path : absolutePath, baseName, buildNormalizedPath, buildPath, dirName, relativePath;
import std.stdio : File;
import std.typecons : Nullable, nullable;
import std.uuid : randomUUID;
import uim.dfiles.domain.entities.user;
import uim.dfiles.domain.exceptions.business_exception;
import uim.dfiles.domain.services.paths;
import uim.dfiles.domain.types.file_entry;
import uim.dfiles.ports.storages.file_storage;

/// One directory for everybody: desktop mode.
final class SingleWorkspace : Workspaces
{
    private FileStorage storage;

    this(string root) { storage = new DiskFileStorage(root); }

    FileStorage of(const User user) { return storage; }
}

/// One directory per tenant: server mode.
final class TenantWorkspaces : Workspaces
{
    private string directory;

    this(string directory) { this.directory = directory; }

    FileStorage of(const User user)
    {
        if (!validName(user.tenant)) throw new ForbiddenException;
        const root = buildPath(directory, user.tenant);
        mkdirRecurse(root);
        return new DiskFileStorage(root);
    }
}

/// Symbolic links are neither shown nor followed.
final class DiskFileStorage : FileStorage
{
    private string root;

    this(string root)
    {
        this.root = realPath(root);
        if (!this.root.exists || !this.root.isDir) throw new Exception("not a directory: " ~ root);
    }

    string localPath(string path)
    {
        string current = root;
        foreach (part; normalizePath(path).splitter('/'))
        {
            if (!part.length) continue;
            current = buildPath(current, part);
            if (isLink(current)) throw new ForbiddenException;
        }
        return current;
    }

    Nullable!FileEntry find(string path)
    {
        const local = localPath(path);
        if (!local.exists) return Nullable!FileEntry.init;
        auto e = DirEntry(local);
        // Pipes and devices would block a reader
        if (!e.isDir && !e.isFile) throw new UnsupportedException;
        return nullable(toEntry(normalizePath(path), e));
    }

    FileEntry[] list(string directory)
    {
        const clean = normalizePath(directory), prefix = clean.length ? clean ~ "/" : "";
        FileEntry[] found;
        foreach (e; dirEntries(localPath(clean), SpanMode.shallow, false))
            try
                if (!e.isSymlink && (e.isDir || e.isFile)) found ~= toEntry(prefix ~ e.name.baseName, e);
            catch (FileException) {} // deleted in the meantime
        return found;
    }

    const(ubyte)[] read(string path) { return cast(const(ubyte)[]) std.file.read(localPath(path)); }

    void write(string path, const(ubyte)[] content)
    {
        const target = localPath(path), temporary = temporaryFor(target);
        scope (failure) if (temporary.exists) std.file.remove(temporary);
        std.file.write(temporary, content);
        if (target.exists) setAttributes(temporary, getAttributes(target));
        rename(temporary, target);
    }

    FileSink create(string path) { return new DiskSink(localPath(path)); }

    void createDirectory(string path) { mkdir(localPath(path)); }

    void remove(string path)
    {
        const local = localPath(path);
        if (local.isDir) rmdirRecurse(local);
        else std.file.remove(local);
    }

    void copy(string from, string to) { copyLocal(localPath(from), localPath(to)); }

    void move(string from, string to)
    {
        const source = localPath(from), target = localPath(to);
        try rename(source, target);
        catch (FileException e)
        {
            version (Posix)
            {
                import core.stdc.errno : EXDEV;

                if (e.errno != EXDEV) throw e;
                // Another file system: copy everything first, only then delete
                if (hasSkipped(source)) throw new UnsupportedException;
                copyLocal(source, target);
                if (source.isDir) rmdirRecurse(source);
                else std.file.remove(source);
            }
            else throw e;
        }
    }

    private static void copyLocal(string source, string target)
    {
        scope (failure)
            if (target.exists) target.isDir ? rmdirRecurse(target) : std.file.remove(target);
        if (!source.isDir)
        {
            std.file.copy(source, target, PreserveAttributes.yes);
            return;
        }
        auto entries = dirEntries(source, SpanMode.breadth, false).array; // parents before children
        mkdir(target);
        foreach (e; entries)
        {
            if (e.isSymlink) continue;
            const destination = buildPath(target, relativePath(e.name, source));
            if (e.isDir) mkdirRecurse(destination);
            else if (e.isFile) std.file.copy(e.name, destination, PreserveAttributes.yes);
        }
    }

    /// Copying leaves out links and devices; moving must not lose them.
    private static bool hasSkipped(string source)
    {
        if (!source.isDir) return false;
        foreach (e; dirEntries(source, SpanMode.depth, false))
            if (e.isSymlink || (!e.isDir && !e.isFile)) return true;
        return false;
    }

    private static FileEntry toEntry(string path, DirEntry e)
    {
        return FileEntry(path, e.isDir, e.isDir ? 0 : e.size, e.timeLastModified.stdTime, e.attributes & 511);
    }
}

private final class DiskSink : FileSink
{
    private string target, temporary;
    private File file;

    this(string target)
    {
        this.target = target;
        temporary = temporaryFor(target);
        file = File(temporary, "wb");
    }

    void put(const(ubyte)[] data) { file.rawWrite(data); }

    void commit()
    {
        file.close();
        if (target.exists || isLink(target)) throw new ConflictException("exists");
        rename(temporary, target);
        temporary = null;
    }

    void discard()
    {
        if (!temporary.length) return;
        file.close();
        std.file.remove(temporary);
        temporary = null;
    }
}

private string temporaryFor(string target)
{
    return buildPath(target.dirName, ".dfiles-" ~ randomUUID.toString);
}

/// Also true for links to nowhere, which `exists` does not see.
private bool isLink(string path)
{
    try return attrIsSymlink(getLinkAttributes(path));
    catch (FileException) return false;
}

private string realPath(string path)
{
    version (Posix)
    {
        import core.stdc.stdlib : free;
        import core.sys.posix.stdlib : realpath;
        import std.string : fromStringz, toStringz;

        auto real_ = realpath(path.toStringz, null);
        if (real_ is null) throw new Exception("not found: " ~ path);
        scope (exit) free(real_);
        return real_.fromStringz.idup;
    }
    else return buildNormalizedPath(absolutePath(path));
}
