module uim.dfiles.persistence.repositories.memory_repositories;

import std.typecons : Nullable, nullable;
import uim.dfiles.domain.entities.api_token;
import uim.dfiles.domain.entities.login_session;
import uim.dfiles.domain.entities.user;
import uim.dfiles.ports.repositories.session_repository;
import uim.dfiles.ports.repositories.token_repository;
import uim.dfiles.ports.repositories.user_repository;

private Nullable!T lookUp(T)(T[string] rows, string key)
{
    if (auto row = key in rows) return nullable(*row);
    return Nullable!T.init;
}

class MemoryUserRepository : UserRepository
{
    private User[string] rows;

    final Nullable!User find(string name) { return lookUp(rows, name); }
    final User[] all() { return rows.values; }
    void save(User user) { rows[user.name] = user; }
    void remove(string name) { rows.remove(name); }
}

final class MemorySessionRepository : SessionRepository
{
    private LoginSession[string] rows;

    Nullable!LoginSession find(string id) { return lookUp(rows, id); }
    void save(LoginSession session) { rows[session.id] = session; }
    void remove(string id) { rows.remove(id); }

    void removeUser(string user, string keep = null)
    {
        foreach (row; rows.values)
            if (row.user == user && row.id != keep) rows.remove(row.id);
    }

    void removeExpired(long now)
    {
        foreach (row; rows.values)
            if (row.expires <= now) rows.remove(row.id);
    }
}

class MemoryTokenRepository : TokenRepository
{
    protected ApiToken[string] rows;

    final Nullable!ApiToken find(string id) { return lookUp(rows, id); }

    final ApiToken[] ofUser(string user)
    {
        ApiToken[] found;
        foreach (row; rows)
            if (row.user == user) found ~= row;
        return found;
    }

    void save(ApiToken token) { rows[token.id] = token; }
    void remove(string id) { rows.remove(id); }
    void removeUser(string user) { foreach (row; ofUser(user)) rows.remove(row.id); }
}
