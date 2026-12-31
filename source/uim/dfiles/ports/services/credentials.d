module uim.dfiles.ports.services.credentials;

interface Credentials
{
    /// Rounds for new hashes.
    uint rounds() const;
    /// Hexadecimal, from the system's random source.
    string randomToken(size_t bytes);
    string hash(string password, string salt, uint rounds);
    bool verify(string password, string salt, string expected, uint rounds);
    /// Fast digest; only for random secrets, never for passwords.
    string digest(string secret);
    bool matches(string secret, string digest);
}
