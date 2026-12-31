module uim.dfiles.domain.entities.login_session;

struct LoginSession
{
    string id; /// digest of the secret in the cookie
    string user;
    long expires; /// Unix time
}
