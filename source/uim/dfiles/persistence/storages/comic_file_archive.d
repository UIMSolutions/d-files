module uim.dfiles.persistence.storages.comic_file_archive;

import std.algorithm : filter, splitter;
import std.array : array, replace;
import std.process : execute, ProcessException;
import std.stdio : File;
import std.zip : ArchiveMember, CompressionMethod, ZipArchive;
import uim.dfiles.domain.exceptions.business_exception;
import uim.dfiles.persistence.storages.zip_reader;
import uim.dfiles.ports.storages.comic_archive;

/// ZIP directly, RAR through bsdtar (libarchive).
final class ComicFileArchive : ComicArchive
{
    private enum maxArchive = 500_000_000;

    string[] names(string file)
    {
        if (isZip(file)) return new ZipReader(file).names;
        return bsdtar("-tf", file).splitter('\n').filter!isValid.array;
    }

    const(ubyte)[] read(string file, string name)
    {
        if (isZip(file)) return new ZipReader(file).read(name);
        const data = cast(const(ubyte)[]) bsdtar("-xOf", file, "--", escape(name));
        if (!data.length) throw new NotFoundException;
        return data;
    }

    const(ubyte)[] without(string file, string name)
    {
        auto zip = isZip(file) ? new ZipReader(file) : null;
        auto result = new ZipArchive;
        size_t total;
        foreach (entry; zip ? zip.names : names(file))
        {
            if (entry == name || !entry.length || entry[$ - 1] == '/') continue;
            const data = zip ? zip.read(entry) : read(file, entry);
            total += data.length;
            if (total > maxArchive) throw new UnsupportedException;
            auto member = new ArchiveMember;
            member.name = entry;
            member.expandedData = cast(ubyte[]) data;
            member.compressionMethod = CompressionMethod.none; // images are compressed already
            result.addMember(member);
        }
        return cast(const(ubyte)[]) result.build();
    }

    /// Many .cbr files are ZIP archives.
    private static bool isZip(string file)
    {
        char[2] signature = 0;
        return File(file, "rb").rawRead(signature[]) == "PK";
    }

    private static string bsdtar(string[] arguments...)
    {
        string[] command = ["bsdtar"];
        version (linux) command = ["timeout", "60"] ~ command;
        try
        {
            const r = execute(command ~ arguments, null, imported!"std.process".Config.stderrPassThrough, maxArchive);
            if (r.status == 127) throw new ToolException;
            if (r.status != 0) throw new UnsupportedException;
            return r.output;
        }
        catch (ProcessException) throw new ToolException;
    }

    private static bool isValid(string name)
    {
        import std.utf : UTFException, validate;

        try validate(name);
        catch (UTFException) return false;
        return name.length > 0;
    }

    /// bsdtar treats names as patterns.
    private static string escape(string name)
    {
        return name.replace(`\`, `\\`).replace("*", `\*`).replace("?", `\?`).replace("[", `\[`).replace("]", `\]`);
    }
}
