module uim.dfiles.persistence.mappers.user_mapper;

import uim.dfiles.domain.entities.user;
import uim.dfiles.persistence.records.user_record;

UserRecord toRecord(const User u)
{
    return UserRecord(u.name, u.tenant, u.role, u.salt, u.hash, u.rounds, u.disabled);
}

User toEntity(const UserRecord r)
{
    return User(r.name, r.tenant, r.role, r.salt, r.hash, r.rounds, r.disabled);
}
