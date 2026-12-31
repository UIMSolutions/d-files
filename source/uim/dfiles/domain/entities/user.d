module uim.dfiles.domain.entities.user;

import std.algorithm : all, canFind;
import std.ascii : isDigit, isLower;
import std.utf : byCodeUnit;
import uim.dfiles.domain.enumerations.role;
import uim.dfiles.domain.exceptions.business_exception;

struct User
{
    string name, tenant;
    Role role;
    string salt, hash;
    uint rounds; /// key derivation rounds `hash` was made with
    bool disabled;

    static User create(string name, string tenant, Role role) @safe
    {
        if (!validName(name) || !validName(tenant)) throw new ValidationException;
        return User(name, tenant, role);
    }

    bool sees(const User other) const @safe pure nothrow
    {
        return role == Role.root || (role == Role.admin && tenant == other.tenant);
    }

    /// Nobody manages root or their own account this way.
    bool manages(const User other) const @safe pure nothrow
    {
        return other.role != Role.root && other.name != name && sees(other);
    }
}

/// Tenant names become directory names, so this also keeps them harmless.
bool validName(string s) @safe pure nothrow
{
    return s.length >= 1 && s.length <= 32
        && s.byCodeUnit.all!(c => c.isLower || c.isDigit || c == '_' || c == '-');
}

void checkPassword(string password) @safe pure
{
    if (password.length < 12 || password.length > 1024) throw new ValidationException("password");
}

@safe unittest
{
    assert(validName("a_b-1") && !validName("") && !validName("..") && !validName("a/b") && !validName("Ä"));
    const root = User("root", "default", Role.root), admin = User("a", "x", Role.admin);
    const same = User("b", "x", Role.user), other = User("c", "y", Role.user);
    assert(root.manages(other) && admin.manages(same) && !admin.manages(other));
    assert(!admin.manages(root) && !admin.manages(admin) && !same.manages(same) && !same.sees(same));
}
