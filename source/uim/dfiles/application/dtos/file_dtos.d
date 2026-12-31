module uim.dfiles.application.dtos.file_dtos;

import std.datetime.systime : SysTime;
import std.datetime.timezone : UTC;
import std.format : format;
import std.path : baseName, extension;
import uim.dfiles.domain.types.file_entry;

struct EntryDto
{
    string path;
    bool dir;
    ulong size;
    string modified; /// ISO 8601, UTC
}

EntryDto toDto(const FileEntry e)
{
    return EntryDto(e.path, e.directory, e.size, isoTime(e.modified));
}

struct InfoDto
{
    string path, name, type;
    bool dir;
    ulong size;
    string modified, permissions;
    long items = -1; /// entries of a directory
}

InfoDto toInfo(const FileEntry e, long items)
{
    return InfoDto(e.path, e.path.baseName, e.directory ? "" : e.path.extension, e.directory, e.size,
        isoTime(e.modified), format("%03o", e.permissions), items);
}

private string isoTime(long stdTime)
{
    import core.time : Duration;

    auto t = SysTime(stdTime, UTC());
    t.fracSecs = Duration.zero;
    return t.toISOExtString;
}

struct SearchResult
{
    EntryDto[] entries;
    bool truncated; /// stopped at the limit of results or time
}

struct TextDto
{
    string content;
    string version_; /// send it back when saving
}

/// Either `data` or the real path of a `file`. An empty type means: not displayable, download it.
struct Preview
{
    string type;
    const(ubyte)[] data;
    string file;
}
