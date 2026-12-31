module uim.dfiles.ports.storages.comic_archive;

/// Reads CBZ and CBR files, given by their real path.
interface ComicArchive
{
    string[] names(string file);
    const(ubyte)[] read(string file, string name);
    /// New CBZ with everything from `file` except `name`.
    const(ubyte)[] without(string file, string name);
}
