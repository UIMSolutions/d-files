module uim.dfiles.infrastructure.security.pbkdf2_credentials;

import std.digest : secureEqual, toHexString;
import std.digest.sha : sha256Of;
import std.string : representation;
import vibe.crypto.cryptorand : SystemRNG;
import uim.dfiles.ports.services.background;
import uim.dfiles.ports.services.credentials;

private extern (C) nothrow @nogc
{
    const(void)* EVP_sha256();
    int PKCS5_PBKDF2_HMAC(const char* pass, int passLength, const ubyte* salt, int saltLength,
        int rounds, const void* digest, int keyLength, ubyte* key);
}

/// PBKDF2-HMAC-SHA256 from OpenSSL, which TLS needs anyway.
final class Pbkdf2Credentials : Credentials
{
    private Background background;
    private uint rounds_;
    private SystemRNG random;

    /// 600 000 rounds are the OWASP recommendation for SHA-256.
    this(Background background, uint rounds = 600_000)
    {
        this.background = background;
        rounds_ = rounds;
        random = new SystemRNG;
    }

    uint rounds() const { return rounds_; }

    string randomToken(size_t bytes)
    {
        auto buffer = new ubyte[bytes];
        random.read(buffer);
        return buffer.toHexString.idup;
    }

    string hash(string password, string salt, uint rounds)
    {
        return background.compute({
            ubyte[32] key;
            if (PKCS5_PBKDF2_HMAC(password.ptr, cast(int) password.length, salt.representation.ptr,
                cast(int) salt.length, rounds, EVP_sha256(), key.length, key.ptr) != 1)
                throw new Exception("PBKDF2 failed");
            return key[].toHexString.idup;
        });
    }

    bool verify(string password, string salt, string expected, uint rounds)
    {
        return secureEqual(hash(password, salt, rounds), expected);
    }

    string digest(string secret) { return sha256Of(secret).toHexString.idup; }

    bool matches(string secret, string digest) { return secureEqual(this.digest(secret), digest); }
}

unittest
{
    auto c = new Pbkdf2Credentials(new InlineBackground);
    // Reference: hashlib.pbkdf2_hmac("sha256", b"password", b"salt", 100000); also the format of version 0.1
    enum expected = "0394A2EDE332C9A13EB82E9B24631604C31DF978B4E2F0FBD2C549944F9D79A5";
    assert(c.verify("password", "salt", expected, 100_000));
    assert(!c.verify("Password", "salt", expected, 100_000));
    assert(c.randomToken(16).length == 32 && c.randomToken(16) != c.randomToken(16));
    assert(c.matches("a", c.digest("a")) && !c.matches("b", c.digest("a")));
}
