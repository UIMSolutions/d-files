module uim.dfiles.presentation.rest.accounts_api;

import std.conv : to;
import vibe.data.json : Json;
import vibe.http.router : URLRouter;
import vibe.http.server;
import vibe.http.status : HTTPStatus;
import uim.dfiles.application.dtos.account_dtos;
import uim.dfiles.domain.types.caller;
import uim.dfiles.ports.usecases.accounts_usecase;
import uim.dfiles.presentation.http.access;

/// Login, users and API tokens; server mode only.
final class AccountsApi
{
    private AccountsUseCase accounts;
    private Access access;

    this(AccountsUseCase accounts, Access access)
    {
        this.accounts = accounts;
        this.access = access;
    }

    void register(URLRouter router)
    {
        router.post("/api/v1/session", access.open(&login));
        router.delete_("/api/v1/session", access.secured(&logout));
        router.put("/api/v1/me/password", access.secured(&changePassword));
        router.get("/api/v1/users", access.secured(&users));
        router.post("/api/v1/users", access.secured(&addUser));
        router.patch("/api/v1/users/:name", access.secured(&changeUser));
        router.delete_("/api/v1/users/:name", access.secured(&removeUser));
        router.get("/api/v1/tokens", access.secured(&tokens));
        router.post("/api/v1/tokens", access.secured(&addToken));
        router.delete_("/api/v1/tokens/:id", access.secured(&removeToken));
    }

    private void login(HTTPServerRequest req, HTTPServerResponse res)
    {
        access.requireOwnPage(req);
        auto data = jsonBody(req);
        access.setCookie(res, accounts.login(data.text("name"), data.text("password"), access.address(req)));
        done(res);
    }

    private void logout(HTTPServerRequest req, HTTPServerResponse res, Caller caller)
    {
        accounts.logout(caller);
        access.setCookie(res, "");
        done(res);
    }

    private void changePassword(HTTPServerRequest req, HTTPServerResponse res, Caller caller)
    {
        auto data = jsonBody(req);
        accounts.changePassword(caller, data.text("current"), data.text("password"));
        done(res);
    }

    private void users(HTTPServerRequest req, HTTPServerResponse res, Caller caller)
    {
        res.writeJsonBody(accounts.users(caller));
    }

    private void addUser(HTTPServerRequest req, HTTPServerResponse res, Caller caller)
    {
        auto data = jsonBody(req);
        accounts.addUser(caller, NewUser(data.text("name"), data.text("password"), data.text("tenant"),
            data.text("role")));
        done(res, HTTPStatus.created);
    }

    private void changeUser(HTTPServerRequest req, HTTPServerResponse res, Caller caller)
    {
        auto data = jsonBody(req);
        accounts.changeUser(caller, req.params["name"], UserChange(data.text("password"), data.text("role"),
            data["disabled"].type == Json.Type.bool_, data.flag("disabled")));
        done(res);
    }

    private void removeUser(HTTPServerRequest req, HTTPServerResponse res, Caller caller)
    {
        accounts.removeUser(caller, req.params["name"]);
        done(res);
    }

    private void tokens(HTTPServerRequest req, HTTPServerResponse res, Caller caller)
    {
        res.writeJsonBody(accounts.tokens(caller));
    }

    private void addToken(HTTPServerRequest req, HTTPServerResponse res, Caller caller)
    {
        auto data = jsonBody(req);
        const token = accounts.addToken(caller, NewToken(data.text("label"), data.flag("readOnly"),
            data["days"].opt!long));
        res.writeJsonBody(["token": token], HTTPStatus.created);
    }

    private void removeToken(HTTPServerRequest req, HTTPServerResponse res, Caller caller)
    {
        accounts.removeToken(caller, req.params["id"]);
        done(res);
    }

    private static void done(HTTPServerResponse res, HTTPStatus status = HTTPStatus.ok)
    {
        res.writeJsonBody(["ok": true], status);
    }
}
