module uim.dfiles.application.usecases.manage_files;

import core.time : MonoTime, seconds;
import std.algorithm : canFind, map, sort;
import std.array : array;
import std.datetime.systime : Clock;
import std.digest : toHexString;
import std.digest.sha : sha256Of;
import std.path : baseName, dirName, extension;
import std.uni : sicmp, toLower;
import std.utf : validate, UTFException;
import uim.dfiles.application.dtos.file_dtos;
import uim.dfiles.domain.entities.user;
import uim.dfiles.domain.exceptions.business_exception;
import uim.dfiles.domain.services.paths;
import uim.dfiles.domain.types.file_entry;
import uim.dfiles.domain.types.search_filter;
import uim.dfiles.ports.gateways.document_tools;
import uim.dfiles.ports.storages.file_storage;
import uim.dfiles.ports.usecases.files_usecase;

/// Has no state of its own, so it may run in several threads at once.
final class ManageFiles : FilesUseCase
{
    private enum maxText = 2_000_000, maxSearchedText = 10_000_000, maxResults = 500;
    private enum searchTime = 30.seconds;

    private Workspaces workspaces;
    private DocumentTools tools;

    this(Workspaces workspaces, DocumentTools tools)
    {
        this.workspaces = workspaces;
        this.tools = tools;
    }

    EntryDto[] list(User user, string path)
    {
        auto files = workspaces.of(user);
        auto entries = files.list(directory(files, normalizePath(path)).path);
        entries.sort!((a, b) => a.directory != b.directory ? a.directory : a.path < b.path);
        return entries.map!(e => e.toDto).array;
    }

    SearchResult search(User user, string path, SearchFilter filter)
    {
        auto files = workspaces.of(user);
        filter.text = filter.text.toLower;
        const now = Clock.currStdTime, end = MonoTime.currTime + searchTime;
        SearchResult result;
        string[] open = [directory(files, normalizePath(path)).path];
        while (open.length)
        {
            const current = open[$ - 1];
            open = open[0 .. $ - 1];
            FileEntry[] entries;
            try entries = files.list(current);
            catch (Exception) continue; // not readable or just deleted
            foreach (e; entries)
            {
                if (result.entries.length >= maxResults || MonoTime.currTime > end)
                {
                    result.truncated = true;
                    return result;
                }
                if (e.directory) open ~= e.path;
                else if (filter.accepts(e, now) && (!filter.text.length || contains(files, e, filter.text)))
                    result.entries ~= e.toDto;
            }
        }
        return result;
    }

    InfoDto info(User user, string path)
    {
        auto files = workspaces.of(user);
        const entry = existing(files, normalizePath(path));
        long items = -1;
        if (entry.directory)
            try items = files.list(entry.path).length;
            catch (Exception) {} // not readable: leave the number out
        return entry.toInfo(items);
    }

    void create(User user, string path, bool directory)
    {
        auto files = workspaces.of(user);
        const target = vacant(files, path);
        if (directory) files.createDirectory(target);
        else files.write(target, null);
    }

    FileSink upload(User user, string path)
    {
        auto files = workspaces.of(user);
        return files.create(vacant(files, path));
    }

    void remove(User user, string path)
    {
        auto files = workspaces.of(user);
        files.remove(existing(files, entryPath(path)).path);
    }

    void transfer(User user, string from, string to, bool move)
    {
        auto files = workspaces.of(user);
        const source = existing(files, entryPath(from)).path;
        if (entryPath(to).isInside(source) && entryPath(to) != source) throw new ValidationException;
        const target = vacant(files, to);
        if (move) files.move(source, target);
        else files.copy(source, target);
    }

    TextDto readText(User user, string path)
    {
        auto files = workspaces.of(user);
        const entry = file(files, path, maxText);
        const text = cast(const(char)[]) files.read(entry.path);
        try validate(text);
        catch (UTFException) throw new UnsupportedException;
        return TextDto(text.idup, version_(text));
    }

    string saveText(User user, string path, string expected, string content)
    {
        auto files = workspaces.of(user);
        const entry = file(files, path, maxText);
        // Someone else has saved in the meantime. Times are too coarse to tell two quick changes apart.
        if (version_(files.read(entry.path)) != expected) throw new ConflictException("conflict");
        files.write(entry.path, cast(const(ubyte)[]) content);
        return version_(content);
    }

    private static string version_(const(void)[] content)
    {
        return sha256Of(cast(const(ubyte)[]) content).toHexString.idup;
    }

    string download(User user, string path)
    {
        auto files = workspaces.of(user);
        return files.localPath(file(files, path, ulong.max).path);
    }

    private bool contains(FileStorage files, const FileEntry e, string needle)
    {
        if (e.path.baseName.toLower.canFind(needle)) return true;
        try
        {
            if (sicmp(e.path.extension, ".pdf") == 0)
                return tools.pdfText(files.localPath(e.path)).toLower.canFind(needle);
            if (e.size > maxSearchedText) return false;
            const text = cast(const(char)[]) files.read(e.path);
            if (text[0 .. $ < 4096 ? $ : 4096].canFind('\0')) return false;
            validate(text);
            return text.toLower.canFind(needle);
        }
        catch (Exception)
            return false; // binary, not readable, or no pdftotext
    }

    package static FileEntry existing(FileStorage files, string path)
    {
        const entry = files.find(path);
        if (entry.isNull) throw new NotFoundException;
        return entry.get;
    }

    private static FileEntry directory(FileStorage files, string path)
    {
        const entry = existing(files, path);
        if (!entry.directory) throw new NotFoundException;
        return entry;
    }

    package static FileEntry file(FileStorage files, string path, ulong limit)
    {
        const entry = existing(files, entryPath(path));
        if (entry.directory || entry.size > limit) throw new UnsupportedException;
        return entry;
    }

    /// New target: the parent exists and the name is free.
    package static string vacant(FileStorage files, string path)
    {
        const target = entryPath(path);
        if (!files.find(target).isNull) throw new ConflictException("exists");
        const parent = target.dirName;
        directory(files, parent == "." ? "" : parent);
        return target;
    }
}
