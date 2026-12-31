module uim.dfiles.presentation.http.server;

import std.conv : to;
import vibe.http.fileserver : HTTPFileServerSettings, serveStaticFiles;
import vibe.http.router : URLRouter;
import vibe.http.server;
import vibe.http.status : HTTPStatus;
import vibe.stream.tls : createTLSContext, TLSContextKind;
import uim.dfiles.domain.types.caller;
import uim.dfiles.infrastructure.configuration.settings;
import uim.dfiles.ports.services.background;
import uim.dfiles.ports.usecases.accounts_usecase;
import uim.dfiles.ports.usecases.files_usecase;
import uim.dfiles.presentation.http.access;
import uim.dfiles.presentation.rest.accounts_api;
import uim.dfiles.presentation.rest.files_api;

struct Services
{
    AccountsUseCase accounts;
    FilesUseCase files;
    PreviewUseCase previews;
    ComicsUseCase comics;
    Background background;
}

/// Desktop mode: exchanges the key in the start address for a session, once.
struct DesktopEntry
{
    string key, user;
}

HTTPListener startServer(const Settings config, Services services, DesktopEntry entry = DesktopEntry.init)
{
    auto settings = new HTTPServerSettings;
    settings.port = config.port;
    settings.bindAddresses = [config.bind];
    settings.maxRequestSize = config.uploadMB * 1024UL * 1024;
    settings.serverString = null;
    settings.errorPageHandler = (HTTPServerRequest req, HTTPServerResponse res, HTTPServerErrorInfo error) @safe {
        writeError(req, res, error);
    };
    if (config.tlsCert.length)
    {
        settings.tlsContext = createTLSContext(TLSContextKind.server);
        settings.tlsContext.useCertificateChainFile(config.tlsCert);
        settings.tlsContext.usePrivateKeyFile(config.tlsKey);
    }

    auto router = new URLRouter;
    auto access = new Access(services.accounts, config);
    const desktop = config.mode == Mode.desktop, secure = config.secure;
    router.any("*", (HTTPServerRequest req, HTTPServerResponse res) @safe {
        res.headers["Content-Security-Policy"] = "default-src 'self'; img-src 'self' data:; object-src 'none'; "
            ~ "base-uri 'none'; form-action 'self'; frame-ancestors 'none'";
        res.headers["X-Content-Type-Options"] = "nosniff";
        res.headers["Referrer-Policy"] = "no-referrer";
        res.headers["Cross-Origin-Resource-Policy"] = "same-origin";
        res.headers["Cross-Origin-Opener-Policy"] = "same-origin";
        if (secure) res.headers["Strict-Transport-Security"] = "max-age=31536000";
        // A foreign name that points to 127.0.0.1 would let a web page in (DNS rebinding)
        if (desktop && !req.host.isLoopback)
            res.writeJsonBody(["error": "forbidden"], HTTPStatus.forbidden);
    });

    router.get("/api/v1/health", access.open((req, res) { res.writeJsonBody(["status": "ok"]); }));
    router.get("/api/v1/me", access.secured((HTTPServerRequest req, HTTPServerResponse res, Caller caller) {
        res.writeJsonBody(["name": caller.user.name, "tenant": caller.user.tenant,
            "role": caller.user.role.to!string, "mode": config.mode.to!string]);
    }));
    if (desktop) router.get("/desktop", access.open(desktopLogin(services.accounts, access, entry)));
    else new AccountsApi(services.accounts, access).register(router);
    new FilesApi(services.files, services.previews, services.comics, services.background).register(router, access);

    auto statics = new HTTPFileServerSettings;
    statics.cacheControl = "no-cache"; // ask every time, usually answered with 304
    router.get("*", serveStaticFiles(config.publicDir, statics)); // last: catches everything else
    return listenHTTP(settings, router);
}

private OpenHandler desktopLogin(AccountsUseCase accounts, Access access, DesktopEntry entry)
{
    import std.digest : secureEqual;

    return (HTTPServerRequest req, HTTPServerResponse res) {
        import uim.dfiles.domain.exceptions.business_exception : LoginException;

        // The address is visible to other local users, for example in the process list
        if (!entry.key.length || !secureEqual(req.query.get("key", ""), entry.key)) throw new LoginException("session");
        entry.key = null;
        access.setCookie(res, accounts.openSession(entry.user));
        res.redirect("/");
    };
}

private bool isLoopback(string host) @safe
{
    import std.string : lastIndexOf;

    const colon = host.lastIndexOf(':');
    const name = colon < 0 ? host : host[0 .. colon];
    return name == "127.0.0.1" || name == "localhost";
}

/// Never shows internals; those go to the log.
private void writeError(HTTPServerRequest req, HTTPServerResponse res, HTTPServerErrorInfo error) @safe
{
    import vibe.core.log : logError;

    if (error.code >= 500) logError("%s %s: %s", req.method, req.requestPath, error.message);
    string key;
    switch (error.code)
    {
        case 400: key = "invalid"; break;
        case 404: key = "notFound"; break;
        case 413, 415: key = "unsupported"; break;
        default: key = error.code < 500 ? "invalid" : "internal";
    }
    res.writeJsonBody(["error": key], error.code);
}
