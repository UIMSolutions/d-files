module tests.accounts_test;

import std.exception : assertThrown;
import std.file : exists, mkdirRecurse, readText, rmdirRecurse, tempDir, write;
import std.path : buildPath;
import std.algorithm : canFind;
import std.uuid : randomUUID;
import uim.dfiles.application.dtos.account_dtos;
import uim.dfiles.application.usecases.accounts;
import uim.dfiles.domain.enumerations.role;
import uim.dfiles.domain.exceptions.business_exception;
import uim.dfiles.infrastructure.logging.file_audit;
import uim.dfiles.infrastructure.security.pbkdf2_credentials;
import uim.dfiles.persistence.repositories.file_repositories;
import uim.dfiles.persistence.repositories.memory_repositories;
import uim.dfiles.ports.services.background;

private enum pw = "correct horse", other = "another secret";

private struct Fixture
{
    long time = 1000;
    MemoryUserRepository users;
    Accounts accounts;
}

private Fixture* fixture()
{
    auto f = new Fixture;
    f.users = new MemoryUserRepository;
    f.accounts = new Accounts(f.users, new MemorySessionRepository, new MemoryTokenRepository,
        new Pbkdf2Credentials(new InlineBackground, 10), new NoAudit, 3600, () => f.time);
    f.accounts.setUp(pw);
    auto root = f.accounts.bySession(f.accounts.login("root", pw, "ip"));
    f.accounts.addUser(root, NewUser("anna", pw, "a", "admin"));
    f.accounts.addUser(root, NewUser("ulf", pw, "a", "user"));
    f.accounts.addUser(root, NewUser("berta", pw, "b", "user"));
    return f;
}

/// Login, expiry, logout
unittest
{
    auto f = fixture();
    with (f.accounts)
    {
        assertThrown!LoginException(login("root", "wrong", "ip"));
        assertThrown!LoginException(login("nobody", pw, "ip"));
        assertThrown!LoginException(bySession(""));
        const secret = login("ulf", pw, "ip");
        assert(bySession(secret).user.name == "ulf");
        f.time += 3600;
        assertThrown!LoginException(bySession(secret));
        const second = login("ulf", pw, "ip");
        logout(bySession(second));
        assertThrown!LoginException(bySession(second));
    }
}

/// Too many attempts stop even the right password, but only from that address
unittest
{
    auto f = fixture();
    foreach (_; 0 .. 10) assertThrown!LoginException(f.accounts.login("ulf", "wrong", "x"));
    assertThrown!ThrottledException(f.accounts.login("ulf", pw, "x"));
    f.accounts.login("ulf", pw, "y");
    f.time += 15 * 60;
    f.accounts.login("ulf", pw, "x");
}

/// Admins stay within their tenant, users manage nobody
unittest
{
    auto f = fixture();
    with (f.accounts)
    {
        auto anna = bySession(login("anna", pw, "ip")), ulf = bySession(login("ulf", pw, "ip"));
        assert(users(anna).length == 2);
        assertThrown!ForbiddenException(users(ulf));
        assertThrown!NotFoundException(removeUser(anna, "berta"));
        assertThrown!NotFoundException(changeUser(anna, "root", UserChange(other)));
        assertThrown!ForbiddenException(changeUser(anna, "anna", UserChange("", "user")));
        assertThrown!ValidationException(addUser(anna, NewUser("x", pw, "a", "root")));
        assertThrown!ValidationException(addUser(anna, NewUser("../x", pw, "a", "user")));
        assertThrown!ValidationException(addUser(anna, NewUser("x", "short", "a", "user")));
        assertThrown!ConflictException(addUser(anna, NewUser("berta", pw, "a", "user")));
        addUser(anna, NewUser("new", pw, "b", "user"));
        assert(f.users.find("new").get.tenant == "a"); // not what the request says
    }
}

/// Disabling, new passwords and deleting take effect at once
unittest
{
    auto f = fixture();
    with (f.accounts)
    {
        auto root = bySession(login("root", pw, "ip"));
        auto secret = login("ulf", pw, "ip");
        auto token = addToken(bySession(secret), NewToken("t", false, 30));
        changeUser(root, "ulf", UserChange("", "", true, true));
        assertThrown!LoginException(bySession(secret));
        assertThrown!LoginException(byToken(token));
        assertThrown!LoginException(login("ulf", pw, "ip"));
        changeUser(root, "ulf", UserChange("", "", true, false));
        assert(byToken(token).user.name == "ulf");

        secret = login("ulf", pw, "ip");
        changeUser(root, "ulf", UserChange(other));
        assertThrown!LoginException(bySession(secret));
        assertThrown!LoginException(byToken(token));

        secret = login("ulf", other, "ip");
        const second = login("ulf", other, "ip");
        assertThrown!LoginException(changePassword(bySession(secret), "wrong", pw));
        changePassword(bySession(secret), other, pw);
        bySession(secret); // stays, all others end
        assertThrown!LoginException(bySession(second));

        token = addToken(bySession(secret), NewToken("t", false, 30));
        removeUser(root, "ulf");
        addUser(root, NewUser("ulf", pw, "b", "user"));
        assertThrown!LoginException(byToken(token)); // not inherited by the new account
    }
}

/// API tokens
unittest
{
    auto f = fixture();
    with (f.accounts)
    {
        auto anna = bySession(login("anna", pw, "ip")), ulf = bySession(login("ulf", pw, "ip"));
        const token = addToken(anna, NewToken("backup", true, 1));
        auto caller = byToken(token);
        assert(caller.readOnly && caller.user.name == "anna");
        assertThrown!LoginException(byToken(token[0 .. $ - 1] ~ (token[$ - 1] == '0' ? "1" : "0")));
        assertThrown!LoginException(byToken("nonsense"));
        // A token reaches neither accounts nor tokens
        assertThrown!ForbiddenException(users(caller));
        assertThrown!ForbiddenException(addToken(caller, NewToken("more", false, 1)));
        assertThrown!ForbiddenException(changePassword(caller, pw, other));
        assertThrown!ValidationException(addToken(anna, NewToken("", false, 1)));
        assertThrown!ValidationException(addToken(anna, NewToken("x", false, 0)));
        assertThrown!NotFoundException(removeToken(ulf, tokens(anna)[0].id));
        f.time += 86_400;
        assertThrown!LoginException(byToken(token));
    }
}

/// Files survive a restart; a file from version 0.1 works and gets a stronger hash at login
unittest
{
    const dir = buildPath(tempDir, "dfiles-test-" ~ randomUUID.toString);
    mkdirRecurse(dir);
    scope (exit) rmdirRecurse(dir);
    auto old = new Pbkdf2Credentials(new InlineBackground);
    write(buildPath(dir, "users.json"), `[{"name":"root","tenant":"default","role":"root","salt":"AB","hash":"`
        ~ old.hash(pw, "AB", 100_000) ~ `"}]`);

    Accounts open()
    {
        return new Accounts(new FileUserRepository(dir), new MemorySessionRepository, new FileTokenRepository(dir),
            new Pbkdf2Credentials(new InlineBackground, 100_001), new FileAudit(dir));
    }

    auto accounts = open();
    accounts.setUp("ignored, there are users");
    const token = accounts.addToken(accounts.bySession(accounts.login("root", pw, "ip")), NewToken("t", false, 1));
    assert(new FileUserRepository(dir).find("root").get.rounds == 100_001);
    accounts = open();
    accounts.login("root", pw, "ip");
    assert(accounts.byToken(token).user.role == Role.root);
    assert(!buildPath(dir, "tokens.json").readText.canFind(token[$ - 64 .. $]));
    assert(buildPath(dir, "audit.log").readText.canFind(`"event":"token-added"`));
    version (Posix)
    {
        import std.file : getAttributes;

        assert((buildPath(dir, "users.json").getAttributes & 63) == 0);
    }
}
