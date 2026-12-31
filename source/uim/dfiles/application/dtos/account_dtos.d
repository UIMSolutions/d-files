module uim.dfiles.application.dtos.account_dtos;

import std.conv : to;
import uim.dfiles.domain.entities.api_token;
import uim.dfiles.domain.entities.user;

struct UserDto
{
    string name, tenant, role;
    bool disabled;
    bool editable; /// the caller may change or delete this account
}

UserDto toDto(const User user, const User viewer)
{
    return UserDto(user.name, user.tenant, user.role.to!string, user.disabled, viewer.manages(user));
}

struct NewUser { string name, password, tenant, role; }

/// Empty strings leave the value unchanged.
struct UserChange
{
    string password, role;
    bool setDisabled, disabled;
}

struct TokenDto
{
    string id, label;
    bool readOnly;
    long expires;
}

TokenDto toDto(const ApiToken token) { return TokenDto(token.id, token.label, token.readOnly, token.expires); }

struct NewToken { string label; bool readOnly; long days; }
