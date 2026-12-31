module uim.dfiles.domain.entities.api_token;

struct ApiToken
{
    string id;
    string user, label;
    string digest; /// of the secret part; the secret itself is never stored
    bool readOnly;
    long expires; /// Unix time
}
