module uim.dfiles.ports.repositories.token_repository;

import std.typecons : Nullable;
import uim.dfiles.domain.entities.api_token;

interface TokenRepository
{
    Nullable!ApiToken find(string id);
    ApiToken[] ofUser(string user);
    void save(ApiToken token);
    void remove(string id);
    void removeUser(string user);
}
