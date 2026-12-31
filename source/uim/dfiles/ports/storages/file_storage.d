module uim.dfiles.ports.storages.file_storage;

import std.typecons : Nullable;
import uim.dfiles.domain.entities.user;
import uim.dfiles.domain.types.file_entry;

/// Files of one workspace. All paths are relative to it; none may leave it, also not through links.
interface FileStorage
{
    Nullable!FileEntry find(string path);
    FileEntry[] list(string directory);
    const(ubyte)[] read(string path);
    /// Replaces the content in one step and keeps the permissions.
    void write(string path, const(ubyte)[] content);
    /// For content that arrives in pieces. `path` appears only on commit.
    FileSink create(string path);
    void createDirectory(string path);
    void remove(string path);
    void copy(string from, string to);
    void move(string from, string to);
    /// Real path, for external programs and for sending files.
    string localPath(string path);
}

interface FileSink
{
    void put(const(ubyte)[] data);
    void commit();
    /// Does nothing after commit.
    void discard();
}

interface Workspaces
{
    FileStorage of(const User user);
}
