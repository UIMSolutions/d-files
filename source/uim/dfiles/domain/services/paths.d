module uim.dfiles.domain.services.paths;

import std.algorithm : canFind, startsWith;
import std.array : join, split;
import uim.dfiles.domain.exceptions.business_exception;

/// Clean relative path. Refuses everything that could leave the workspace.
string normalizePath(string path) @safe pure
{
    string[] parts;
    foreach (part; path.split('/'))
    {
        if (!part.length || part == ".") continue;
        if (part == ".." || part.canFind('\0')) throw new ForbiddenException;
        version (Windows)
            if (part.canFind('\\') || part.canFind(':')) throw new ForbiddenException;
        parts ~= part;
    }
    return parts.join('/');
}

/// The same, but not the workspace itself.
string entryPath(string path) @safe pure
{
    auto clean = normalizePath(path);
    if (!clean.length) throw new ForbiddenException;
    return clean;
}

bool isInside(string path, string directory) @safe pure nothrow
{
    return path == directory || path.startsWith(directory ~ "/");
}

@safe unittest
{
    import std.exception : assertThrown;

    assert(normalizePath("/a//./b/") == "a/b" && normalizePath("") == "");
    assertThrown!ForbiddenException(normalizePath("a/../b"));
    assertThrown!ForbiddenException(normalizePath("a\0"));
    assertThrown!ForbiddenException(entryPath("/"));
    assert(isInside("a/b", "a") && !isInside("ab", "a"));
}
