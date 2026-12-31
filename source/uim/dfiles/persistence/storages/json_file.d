module uim.dfiles.persistence.storages.json_file;

import std.file : exists, mkdirRecurse, readText, rename, setAttributes, write;
import std.path : dirName;
import vibe.data.json : deserializeJson, serializeToPrettyJson;

T[] loadRows(T)(string path)
{
    if (!path.exists) return null;
    try return deserializeJson!(T[])(path.readText);
    catch (Exception e) throw new Exception(path ~ ": " ~ e.msg);
}

/// Write then rename, so a crash never leaves half a file. Only the owner may read it.
void storeRows(T)(string path, T[] rows)
{
    mkdirRecurse(path.dirName);
    const temporary = path ~ ".tmp";
    write(temporary, "");
    version (Posix) setAttributes(temporary, 384); // 0600, before there is content
    write(temporary, serializeToPrettyJson(rows));
    rename(temporary, path);
}
