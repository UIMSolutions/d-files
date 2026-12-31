module uim.dfiles.persistence.records.user_record;

import vibe.data.serialization : byName, optional;
import uim.dfiles.domain.enumerations.role;

/// Files of version 0.1 have neither `rounds` nor `disabled`.
struct UserRecord
{
    string name, tenant;
    @byName Role role;
    string salt, hash;
    @optional uint rounds = 100_000;
    @optional bool disabled;
}
