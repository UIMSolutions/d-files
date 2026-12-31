module uim.dfiles.ports.repositories.session_repository;

import std.typecons : Nullable;
import uim.dfiles.domain.entities.login_session;

interface SessionRepository
{
    Nullable!LoginSession find(string id);
    void save(LoginSession session);
    void remove(string id);
    /// Ends all sessions of `user` except `keep`.
    void removeUser(string user, string keep = null);
    void removeExpired(long now);
}
