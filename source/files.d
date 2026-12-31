module files;
import std;

struct Entry { string path; bool dir; ulong size; long age; }
struct Filter { string text, type; ulong minKB, maxKB; long minDays, maxDays = long.max; }

/// Pfad innerhalb der Wurzel auflösen; Ausbruch und Symlinks werden abgelehnt.
string safePath(string root, string rel) {
    if (root.exists && root.isSymlink) return null;
    auto p = buildNormalizedPath(root, "./" ~ rel);
    if (p != root && !p.startsWith(root.endsWith(dirSeparator) ? root : root ~ dirSeparator))
        return null;
    for (auto c = p; c.length > root.length; c = dirName(c))
        if (c.exists && c.isSymlink) return null;
    return p;
}
private Entry entry(string root, DirEntry e) {
    return Entry(relativePath(e.name, root).replace("\\", "/"), e.isDir,
        e.isDir ? 0 : e.size, (Clock.currTime - e.timeLastModified).total!"days");
}
private bool contains(string file, string needle) {
    try {
        if (file.extension.toLower == ".pdf") {
            auto r = execute(["pdftotext", file, "-"]); // optional: poppler-utils
            return r.status == 0 && r.output.toLower.canFind(needle);
        }
        return getSize(file) < 10_000_000 && readText(file).toLower.canFind(needle);
    } catch (Exception) return false; // binär oder nicht lesbar
}
Entry[] list(string root, string dir) {
    Entry[] res;
    foreach (e; dirEntries(dir, SpanMode.shallow, false))
        try if (!e.isSymlink) res ~= entry(root, e); catch (Exception) {}
    res.sort!((a, b) => a.dir != b.dir ? a.dir : a.path < b.path);
    return res;
}
void search(string root, string dir, Filter f, ref Entry[] res) {
    try foreach (e; dirEntries(dir, SpanMode.shallow, false)) {
        if (res.length >= 500) return;
        try {
            if (e.isSymlink) continue;
            if (e.isDir) { search(root, e.name, f, res); continue; }
            auto x = entry(root, e);
            if (f.type.length && e.name.extension.toLower != "." ~ f.type.toLower) continue;
            if (x.size < f.minKB * 1024 || (f.maxKB && x.size > f.maxKB * 1024)) continue;
            if (x.age < f.minDays || x.age > f.maxDays) continue;
            if (f.text.length && !baseName(e.name).toLower.canFind(f.text) && !contains(e.name, f.text)) continue;
            res ~= x;
        } catch (Exception) {}
    } catch (Exception) {} // keine Leserechte
}
