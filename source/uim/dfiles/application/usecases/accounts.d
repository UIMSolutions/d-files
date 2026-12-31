module uim.dfiles.application.usecases.accounts;

import std.algorithm : filter, map, sort, startsWith;
import std.array : array, split;
import std.datetime.systime : Clock;
import std.string : strip;
import uim.dfiles.application.dtos.account_dtos;
import uim.dfiles.application.services.login_throttle;
import uim.dfiles.domain.entities.api_token;
import uim.dfiles.domain.entities.login_session;
import uim.dfiles.domain.entities.user;
import uim.dfiles.domain.enumerations.role;
import uim.dfiles.domain.exceptions.business_exception;
import uim.dfiles.domain.types.caller;
import uim.dfiles.ports.repositories.session_repository;
import uim.dfiles.ports.repositories.token_repository;
import uim.dfiles.ports.repositories.user_repository;
import uim.dfiles.ports.services.audit;
import uim.dfiles.ports.services.credentials;
import uim.dfiles.ports.usecases.accounts_usecase;

/// Hashing a password lets other requests run. Code after it must look at the account again.
final class Accounts : AccountsUseCase
{
    private enum uint attemptsPerName = 10, attemptsPerAddress = 100;
    private enum maxTokens = 50;

    private UserRepository store;
    private SessionRepository sessions;
    private TokenRepository tokenStore;
    private Credentials credentials;
    private Audit audit;
    private LoginThrottle throttle;
    private long sessionSeconds;
    private long delegate() now;

    this(UserRepository store, SessionRepository sessions, TokenRepository tokenStore,
        Credentials credentials, Audit audit, long sessionSeconds = 8 * 3600,
        long delegate() now = null)
    {
        this.store = store;
        this.sessions = sessions;
        this.tokenStore = tokenStore;
        this.credentials = credentials;
        this.audit = audit;
        this.sessionSeconds = sessionSeconds;
        this.now = now ? now : () => Clock.currTime.toUnixTime;
        throttle = new LoginThrottle;
    }

    /// First start: creates root. Does nothing once there are users.
    void setUp(string password)
    {
        if (store.all.length) return;
        checkPassword(password);
        setPassword(User.create("root", "default", Role.root), password);
    }

    string login(string name, string password, string address)
    {
        throttle.attempt("address " ~ address, attemptsPerAddress, now());
        if (!validName(name) || password.length > 1024) throw new LoginException("login");
        const key = "login " ~ name ~ " " ~ address;
        throttle.attempt(key, attemptsPerName, now());

        const found = store.find(name);
        // Unknown names cost the same time, so they cannot be told apart
        const user = found.isNull ? User("", "", Role.user, "-", "-", credentials.rounds) : found.get;
        const matches = credentials.verify(password, user.salt, user.hash, user.rounds);
        if (!matches || !unchanged(user) || user.disabled)
        {
            audit.record("login-failed", name, address);
            throw new LoginException("login");
        }
        throttle.clear(key);
        throttle.forgive("address " ~ address);
        if (user.rounds < credentials.rounds) strengthen(user, password);
        audit.record("login", name, address);
        return openSession(name);
    }

    string openSession(string name)
    {
        sessions.removeExpired(now());
        const secret = credentials.randomToken(32);
        sessions.save(LoginSession(credentials.digest(secret), name, now() + sessionSeconds));
        return secret;
    }

    Caller bySession(string secret)
    {
        if (secret.length)
        {
            const session = sessions.find(credentials.digest(secret));
            if (!session.isNull && session.get.expires > now())
                return Caller(active(session.get.user), session.get.id);
        }
        throw new LoginException("session");
    }

    Caller byToken(string text)
    {
        const parts = text.split("_"); // dfiles_<id>_<secret>
        if (parts.length == 3 && parts[0] == "dfiles")
        {
            const token = tokenStore.find(parts[1]);
            if (!token.isNull && credentials.matches(parts[2], token.get.digest) && token.get.expires > now())
                return Caller(active(token.get.user), null, token.get.readOnly);
        }
        throw new LoginException("session");
    }

    void logout(Caller caller) { sessions.remove(caller.session); }

    void changePassword(Caller caller, string current, string replacement)
    {
        caller.requireSession();
        checkPassword(replacement);
        const key = "change " ~ caller.user.name;
        throttle.attempt(key, attemptsPerName, now());
        if (!credentials.verify(current, caller.user.salt, caller.user.hash, caller.user.rounds)
            || !unchanged(caller.user)) throw new LoginException("login");
        throttle.clear(key);
        setPassword(caller.user, replacement);
        sessions.removeUser(caller.user.name, caller.session);
        audit.record("password-changed", caller.user.name, caller.user.name);
    }

    UserDto[] users(Caller caller)
    {
        requireAdmin(caller);
        auto rows = store.all.filter!(u => caller.user.sees(u)).map!(u => u.toDto(caller.user)).array;
        rows.sort!((a, b) => a.tenant != b.tenant ? a.tenant < b.tenant : a.name < b.name);
        return rows;
    }

    void addUser(Caller caller, NewUser request)
    {
        requireAdmin(caller);
        // The tenant of an admin never comes from the request
        const tenant = caller.user.role == Role.root ? request.tenant : caller.user.tenant;
        auto user = User.create(request.name, tenant, parseRole(request.role));
        checkPassword(request.password);
        if (!store.find(user.name).isNull) throw new ConflictException("exists");
        setPassword(user, request.password);
        audit.record("user-added", caller.user.name, user.name);
    }

    void changeUser(Caller caller, string name, UserChange change)
    {
        auto user = managed(caller, name);
        if (change.role.length) user.role = parseRole(change.role);
        if (change.setDisabled) user.disabled = change.disabled;
        if (change.password.length)
        {
            checkPassword(change.password);
            setPassword(user, change.password);
            tokenStore.removeUser(name);
        }
        else store.save(user);
        sessions.removeUser(name);
        audit.record("user-changed", caller.user.name, name);
    }

    void removeUser(Caller caller, string name)
    {
        managed(caller, name);
        // Otherwise a later account of the same name would inherit them
        sessions.removeUser(name);
        tokenStore.removeUser(name);
        store.remove(name);
        audit.record("user-removed", caller.user.name, name);
    }

    TokenDto[] tokens(Caller caller)
    {
        caller.requireSession();
        auto rows = tokenStore.ofUser(caller.user.name).map!(t => t.toDto).array;
        rows.sort!((a, b) => a.label < b.label);
        return rows;
    }

    string addToken(Caller caller, NewToken request)
    {
        caller.requireSession();
        const label = request.label.strip;
        if (!label.length || label.length > 100 || request.days < 1 || request.days > 366)
            throw new ValidationException;
        if (tokenStore.ofUser(caller.user.name).length >= maxTokens) throw new ValidationException;
        const id = credentials.randomToken(8), secret = credentials.randomToken(32);
        tokenStore.save(ApiToken(id, caller.user.name, label, credentials.digest(secret), request.readOnly,
            now() + request.days * 86_400));
        audit.record("token-added", caller.user.name, id);
        return "dfiles_" ~ id ~ "_" ~ secret;
    }

    void removeToken(Caller caller, string id)
    {
        caller.requireSession();
        const token = tokenStore.find(id);
        if (token.isNull || token.get.user != caller.user.name) throw new NotFoundException;
        tokenStore.remove(id);
        audit.record("token-removed", caller.user.name, id);
    }

    private User active(string name)
    {
        const user = store.find(name);
        if (user.isNull || user.get.disabled) throw new LoginException("session");
        return user.get;
    }

    private bool unchanged(const User user)
    {
        const current = store.find(user.name);
        return !current.isNull && current.get == user;
    }

    private User managed(Caller caller, string name)
    {
        requireAdmin(caller);
        const user = store.find(name);
        // Users of other tenants look the same as missing ones
        if (user.isNull || !caller.user.sees(user.get)) throw new NotFoundException;
        if (!caller.user.manages(user.get)) throw new ForbiddenException;
        return user.get;
    }

    /// `user` is new or as stored apart from the intended change; a concurrent change wins.
    private void setPassword(User user, string password)
    {
        const before = store.find(user.name);
        user.salt = credentials.randomToken(16);
        user.rounds = credentials.rounds;
        user.hash = credentials.hash(password, user.salt, user.rounds);
        if (store.find(user.name) != before) throw new ConflictException("conflict");
        store.save(user);
    }

    /// Moves an old hash to the current number of rounds. Not worth failing a login for.
    private void strengthen(User user, string password)
    {
        try setPassword(user, password);
        catch (ConflictException) {}
    }

    private static void requireAdmin(Caller caller)
    {
        caller.requireSession();
        if (caller.user.role == Role.user) throw new ForbiddenException;
    }

    /// There is exactly one root, so it cannot be assigned.
    private static Role parseRole(string role)
    {
        switch (role)
        {
            case "user": return Role.user;
            case "admin": return Role.admin;
            default: throw new ValidationException;
        }
    }
}
