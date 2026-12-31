module uim.dfiles.persistence.repositories.file_repositories;

import std.algorithm : map;
import std.array : array;
import std.path : buildPath;
import uim.dfiles.domain.entities.api_token;
import uim.dfiles.domain.entities.user;
import uim.dfiles.persistence.mappers.user_mapper;
import uim.dfiles.persistence.records.user_record;
import uim.dfiles.persistence.repositories.memory_repositories;
import uim.dfiles.persistence.storages.json_file;

/// users.json; reads are served from memory. A single process owns the directory.
final class FileUserRepository : MemoryUserRepository
{
    private string path;

    this(string directory)
    {
        path = buildPath(directory, "users.json");
        foreach (record; loadRows!UserRecord(path)) super.save(record.toEntity);
    }

    override void save(User user) { super.save(user); flush(); }
    override void remove(string name) { super.remove(name); flush(); }

    private void flush() { storeRows(path, all.map!toRecord.array); }
}

/// tokens.json; contains digests, not the tokens.
final class FileTokenRepository : MemoryTokenRepository
{
    private string path;

    this(string directory)
    {
        path = buildPath(directory, "tokens.json");
        foreach (token; loadRows!ApiToken(path)) super.save(token);
    }

    override void save(ApiToken token) { super.save(token); flush(); }
    override void remove(string id) { super.remove(id); flush(); }

    override void removeUser(string user)
    {
        if (!ofUser(user).length) return;
        super.removeUser(user);
        flush();
    }

    private void flush() { storeRows(path, rows.values); }
}
