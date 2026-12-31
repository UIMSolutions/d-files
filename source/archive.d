/// Comic-Archive: CBZ über std.zip, echtes RAR (CBR) über bsdtar (libarchive).
module archive;
import std;

enum maxPage = 50_000_000;
enum imageTypes = [".jpg": "image/jpeg", ".jpeg": "image/jpeg", ".png": "image/png",
    ".gif": "image/gif", ".webp": "image/webp"];

private bool isZip(string p) {
    auto f = File(p, "rb"); char[2] sig = 0; f.rawRead(sig[]);
    return sig == "PK"; // viele .cbr sind in Wahrheit ZIP
}
private ZipArchive openZip(string p) {
    enforce(getSize(p) < 500_000_000, "Archiv zu groß");
    return new ZipArchive(std.file.read(p));
}
private static string naturalKey(string s) {
    return s.toLower.replaceAll!(m => m.hit.rightJustify(10, '0'))(regex(`\d+`));
}
string[] pages(string p) {
    string[] names;
    if (isZip(p)) names = openZip(p).directory.keys;
    else {
        auto r = execute(["bsdtar", "-tf", p]);
        enforce(r.status == 0, "Archiv nicht lesbar");
        names = r.output.splitLines;
    }
    return names.filter!(n => n.extension.toLower in imageTypes)
        .array.sort!((a, b) => naturalKey(a) < naturalKey(b)).array;
}
ubyte[] page(string p, string name) {
    if (isZip(p)) {
        auto z = openZip(p); auto m = z.directory[name];
        enforce(m.expandedSize < maxPage, "Seite zu groß");
        return z.expand(m);
    }
    auto pattern = name.replaceAll(regex(`[*?\[\]\\]`), `\$&`);
    auto r = execute(["bsdtar", "-xOf", p, "--", pattern]);
    enforce(r.status == 0 && r.output.length < maxPage, "Seite nicht lesbar");
    return cast(ubyte[]) r.output.dup;
}
/// Schreibt alle Seiten außer `drop` als CBZ nach `target` (RAR selbst ist nicht schreibbar).
void withoutPage(string source, string drop, string target) {
    auto result = new ZipArchive;
    size_t total;
    auto zip = isZip(source) ? openZip(source) : null; // nur einmal einlesen
    auto names = zip ? zip.directory.keys : pages(source); // ZIP: auch ComicInfo.xml behalten
    foreach (name; names.filter!(n => n != drop)) {
        if (zip) enforce(zip.directory[name].expandedSize < maxPage, "Eintrag zu groß");
        auto data = zip ? zip.expand(zip.directory[name]) : page(source, name);
        enforce((total += data.length) < 500_000_000, "Archiv zu groß");
        auto m = new ArchiveMember;
        m.name = name;
        m.expandedData(data);
        m.compressionMethod = CompressionMethod.none;
        result.addMember(m);
    }
    auto tmp = target ~ ".tmp";
    std.file.write(tmp, result.build());
    std.file.rename(tmp, target);
}
