module uim.dfiles.ports.repositories.user_repository;

import std.typecons : Nullable;
import uim.dfiles.domain.entities.user;

interface UserRepository
{
    Nullable!User find(string name);
    User[] all();
    void save(User user);
    void remove(string name);
}
