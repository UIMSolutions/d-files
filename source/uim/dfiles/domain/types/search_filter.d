module uim.dfiles.domain.types.search_filter;

import std.path : extension;
import std.uni : sicmp;
import uim.dfiles.domain.types.file_entry;

struct SearchFilter
{
    string text; /// lower case; looked up in name and content
    string type; /// extension without dot
    ulong minKB, maxKB; /// maxKB 0 = no limit
    long minDays, maxDays = long.max;

    /// Everything except `text`, which needs the content.
    bool accepts(const FileEntry file, long now) const @safe pure
    {
        const days = (now - file.modified) / (10_000_000L * 86_400);
        return (!type.length || sicmp(file.path.extension, "." ~ type) == 0)
            && file.size / 1024.0 >= minKB && (!maxKB || file.size / 1024.0 <= maxKB)
            && days >= minDays && days <= maxDays;
    }
}

@safe unittest
{
    const file = FileEntry("a/b.PDF", false, 3000, 0);
    assert(SearchFilter("", "pdf", 1, 3).accepts(file, 0));
    assert(!SearchFilter("", "txt").accepts(file, 0));
    assert(!SearchFilter("", "", 3).accepts(file, 0));
    assert(!SearchFilter("", "", 0, 2).accepts(file, 0));
    assert(!SearchFilter("", "", 0, 0, 1).accepts(file, 0));
}
