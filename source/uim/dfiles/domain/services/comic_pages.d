module uim.dfiles.domain.services.comic_pages;

import std.algorithm : cmp, filter, map, sort;
import std.array : array;
import std.ascii : isDigit;
import std.path : extension;
import std.uni : toLower;

/// Content type of a page, null if the file is not an image.
string imageType(string name) @safe
{
    switch (name.extension.toLower)
    {
        case ".jpg", ".jpeg": return "image/jpeg";
        case ".png": return "image/png";
        case ".gif": return "image/gif";
        case ".webp": return "image/webp";
        default: return null;
    }
}

/// Images in reading order: page 2 comes before page 10.
string[] comicPages(string[] names) @safe
{
    static struct Page { string name, key; }
    auto found = names.filter!(n => imageType(n) !is null).map!(n => Page(n, sortKey(n))).array;
    found.sort!((a, b) => a.key < b.key);
    return found.map!(p => p.name).array;
}

private string sortKey(string name) @safe
{
    string key, digits;
    void flush()
    {
        foreach (_; digits.length .. 10) key ~= '0';
        key ~= digits;
        digits = null;
    }
    foreach (dchar c; name.toLower)
    {
        if (c < 128 && c.isDigit) { digits ~= cast(char) c; continue; }
        if (digits.length) flush();
        key ~= c;
    }
    if (digits.length) flush();
    return key;
}

@safe unittest
{
    assert(comicPages(["p10.jpg", "ComicInfo.xml", "P2.png", "p1.jpg"]) == ["p1.jpg", "P2.png", "p10.jpg"]);
}
