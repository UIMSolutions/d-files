module uim.dfiles.presentation.http.access;

import std.algorithm : startsWith;
import std.file : FileException;
import std.string : lastIndexOf, strip;
import vibe.data.json : Json, JSONException;
import vibe.http.common : Cookie, enforceHTTP, HTTPMethod;
import vibe.http.server;
import vibe.http.status : HTTPStatus;
import uim.dfiles.domain.exceptions.business_exception;
import uim.dfiles.domain.types.caller;
import uim.dfiles.infrastructure.configuration.settings;
import uim.dfiles.ports.usecases.accounts_usecase;

alias SecuredHandler = void delegate(HTTPServerRequest, HTTPServerResponse, Caller);
alias OpenHandler = void delegate(HTTPServerRequest, HTTPServerResponse);

/// Decides who sends a request. Every API route goes through `secured` or `open`.
final class Access
{
    private AccountsUseCase accounts;
    private const Settings config;

    this(AccountsUseCase accounts, const Settings config)
    {
        this.accounts = accounts;
        this.config = config;
    }

    /// Needs a session cookie or an API token.
    HTTPServerRequestDelegate secured(SecuredHandler handler)
    {
        return open((req, res) {
            const authorization = req.headers.get("Authorization", "");
            Caller caller;
            if (authorization.startsWith("Bearer "))
                caller = accounts.byToken(authorization["Bearer ".length .. $].strip);
            else
            {
                caller = accounts.bySession(req.cookies.get(cookieName, ""));
                requireOwnPage(req);
            }
            if (caller.readOnly && !isReading(req)) throw new ForbiddenException;
            handler(req, res, caller);
        });
    }

    /// Turns business errors into a status and `{"error": key}`.
    HTTPServerRequestDelegate open(OpenHandler handler)
    {
        return (HTTPServerRequest req, HTTPServerResponse res) @trusted {
            res.headers["Cache-Control"] = "no-store";
            try handler(req, res);
            catch (BusinessException e) res.writeJsonBody(["error": e.msg], statusOf(e));
            catch (FileException e)
            {
                if (!isDenied(e)) throw e;
                res.writeJsonBody(["error": "forbidden"], HTTPStatus.forbidden);
            }
        };
    }

    /// Browsers send cookies with requests from other sites, but not this header: it needs a CORS
    /// preflight, which this service never answers.
    void requireOwnPage(HTTPServerRequest req)
    {
        if (!isReading(req) && req.headers.get("X-Requested-With", "") != "d-files") throw new ForbiddenException;
    }

    void setCookie(HTTPServerResponse res, string secret)
    {
        auto cookie = new Cookie;
        cookie.value = secret;
        cookie.path = "/";
        cookie.httpOnly = true;
        cookie.secure = config.secure;
        cookie.sameSite = Cookie.SameSite.strict;
        if (!secret.length) cookie.maxAge = 0;
        res.cookies[cookieName] = cookie;
    }

    /// Behind a proxy the last entry is the one that the proxy itself has added.
    string address(HTTPServerRequest req)
    {
        if (config.behindTlsProxy)
        {
            const list = req.headers.get("X-Forwarded-For", "");
            const last = list[list.lastIndexOf(',') + 1 .. $].strip;
            if (last.length && last.length <= 45) return last;
        }
        return req.clientAddress.toAddressString();
    }

    /// The prefix makes browsers refuse the cookie from other subdomains or over HTTP.
    private string cookieName() const { return config.secure ? "__Host-dfiles" : "dfiles"; }
}

/// JSON object from the body.
Json jsonBody(HTTPServerRequest req)
{
    enforceHTTP(req.contentType == "application/json", HTTPStatus.unsupportedMediaType);
    try enforceHTTP(req.json.type == Json.Type.object, HTTPStatus.badRequest);
    catch (JSONException) throw new ValidationException;
    return req.json;
}

/// Empty if missing or of another type.
string text(Json object, string key) { return object[key].opt!string; }
bool flag(Json object, string key) { return object[key].opt!bool; }

private bool isReading(HTTPServerRequest req)
{
    return req.method == HTTPMethod.GET || req.method == HTTPMethod.HEAD;
}

private bool isDenied(const FileException e)
{
    import core.stdc.errno : EACCES, EPERM;

    return e.errno == EACCES || e.errno == EPERM;
}

private HTTPStatus statusOf(const BusinessException e)
{
    if (cast(const LoginException) e) return HTTPStatus.unauthorized;
    if (cast(const ForbiddenException) e) return HTTPStatus.forbidden;
    if (cast(const NotFoundException) e) return HTTPStatus.notFound;
    if (cast(const ConflictException) e) return HTTPStatus.conflict;
    if (cast(const ThrottledException) e) return HTTPStatus.tooManyRequests;
    if (cast(const UnsupportedException) e) return HTTPStatus.unsupportedMediaType;
    if (cast(const ToolException) e) return HTTPStatus.serviceUnavailable;
    return HTTPStatus.badRequest;
}
