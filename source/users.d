module users;
import std; import vibe.data.json; import vibe.crypto.cryptorand;
import std.digest.hmac, std.digest.sha;

struct User { string name, tenant, role, salt, hash; } // role: root | admin | user

__gshared User[] accounts;
enum db = "data/users.json";

string pbkdf2(string pw, string salt) {
    auto m = hmac!SHA256(pw.representation);
    ubyte[4] one = [0, 0, 0, 1];
    m.put(salt.representation); m.put(one[]);
    ubyte[32] u = m.finish(), t = u;
    foreach (_; 1 .. 100_000) { m.put(u[]); u = m.finish(); t[] ^= u[]; }
    return t[].toHexString.idup;
}
private bool constantTimeEqual(string a, string b) {
    if (a.length != b.length) return false;
    ubyte diff;
    foreach (i; 0 .. a.length) diff |= cast(ubyte)(a[i] ^ b[i]);
    return diff == 0;
}
bool verifyPassword(string pw, string salt, string hash) {
    return constantTimeEqual(pbkdf2(pw, salt), hash);
}
bool validName(string s) { return !matchFirst(s, `^[a-z0-9_-]{1,32}$`).empty; }
void save() { std.file.write(db, accounts.serializeToJsonString()); }
void addUser(string name, string pw, string tenant, string role) {
    ubyte[16] raw; (new SystemRNG).read(raw[]);
    auto salt = raw[].toHexString.idup;
    accounts ~= User(name, tenant, role, salt, pbkdf2(pw, salt));
    save();
}
void initUsers() {
    mkdirRecurse("data");
    if (db.exists) { accounts = deserializeJson!(User[])(readText(db)); return; }
    auto pw = environment.get("ADMIN_PASSWORD");
    if (pw.length < 12) throw new Exception("Erster Start: ADMIN_PASSWORD (min. 12 Zeichen) setzen.");
    addUser("root", pw, "default", "root");
}
