module uim.dfiles.infrastructure.configuration.settings;

import std.algorithm : endsWith;
import std.conv : to;
import std.file : exists, readText, thisExePath;
import std.json : JSONType, JSONValue, parseJSON;
import std.path : buildNormalizedPath, buildPath, dirName;
import uim.foundation.yaml : parseYaml;

enum Mode { desktop, server }

/// Precedence: these defaults < config file < DFILES_* variables < command line.
struct Settings
{
    Mode mode = Mode.desktop;
    ushort port = 0;          /// 0 = any free port on the desktop, 8080 on a server
    string bind = "127.0.0.1";
    string root;              /// desktop: directory to show, default is the home directory
    string dataDir = "data";  /// server: accounts and files
    string publicDir;         /// default: next to the program
    string tlsCert, tlsKey;
    bool behindTlsProxy;      /// a reverse proxy provides HTTPS and sets X-Forwarded-For
    bool officePreview;       /// server only; see README
    uint uploadMB = 1024;
    string adminPassword;     /// environment only; first start

    bool isLocal() const @safe pure { return bind == "127.0.0.1" || bind == "::1"; }
    bool secure() const @safe pure { return tlsCert.length > 0 || behindTlsProxy; }
}

/// `env` is a parameter so tests need no real environment.
Settings loadSettings(const string[string] env)
{
    const path = env.get("DFILES_CONFIG", buildPath(assetDir, "config", "default.yaml"));
    if (!path.exists)
    {
        if ("DFILES_CONFIG" in env) throw new Exception("DFILES_CONFIG not found: " ~ path);
        return readSettings(parseJSON("{}"), env);
    }
    return readSettings(path.endsWith(".json") ? parseJSON(path.readText) : parseYaml(path.readText), env);
}

Settings readSettings(const JSONValue doc, const string[string] env)
{
    Settings s;

    void read(T)(string name, string variable, ref T field)
    {
        try
        {
            if (auto v = variable in env) field = (*v).to!T;
            else if (auto v = name in doc)
                field = v.type == JSONType.string ? v.str.to!T : v.toString.to!T;
        }
        catch (Exception e)
            throw new Exception(variable ~ "/" ~ name ~ ": " ~ e.msg);
    }

    read("mode", "DFILES_MODE", s.mode);
    read("port", "DFILES_PORT", s.port);
    read("bind", "DFILES_BIND", s.bind);
    read("root", "DFILES_ROOT", s.root);
    read("dataDir", "DFILES_DATA_DIR", s.dataDir);
    read("publicDir", "DFILES_PUBLIC_DIR", s.publicDir);
    read("tlsCert", "DFILES_TLS_CERT", s.tlsCert);
    read("tlsKey", "DFILES_TLS_KEY", s.tlsKey);
    read("behindTlsProxy", "DFILES_BEHIND_TLS_PROXY", s.behindTlsProxy);
    read("officePreview", "DFILES_OFFICE_PREVIEW", s.officePreview);
    read("uploadMB", "DFILES_UPLOAD_MB", s.uploadMB);
    s.adminPassword = env.get("DFILES_ADMIN_PASSWORD", "");
    return s;
}

/// Checks the combination once all sources are merged, and fills in what depends on the mode.
Settings complete(Settings s, const string[string] env)
{
    if (!s.publicDir.length) s.publicDir = buildPath(assetDir, "public");
    if (!s.uploadMB) throw new Exception("DFILES_UPLOAD_MB must be at least 1");
    if (s.mode == Mode.desktop)
    {
        s.bind = "127.0.0.1";
        s.tlsCert = s.tlsKey = "";
        s.behindTlsProxy = false;
        s.officePreview = true; // the user's own files, opened with the user's own LibreOffice
        if (!s.root.length) s.root = env.get("HOME", env.get("USERPROFILE", "."));
        return s;
    }
    if (!s.port) s.port = 8080;
    if ((s.tlsCert.length > 0) != (s.tlsKey.length > 0))
        throw new Exception("set DFILES_TLS_CERT and DFILES_TLS_KEY together");
    if (!s.isLocal && !s.secure)
        throw new Exception("DFILES_BIND: access from the network needs HTTPS, "
            ~ "so set DFILES_TLS_CERT and DFILES_TLS_KEY, or DFILES_BEHIND_TLS_PROXY=true");
    return s;
}

/// Where `public` and `config` are: the project directory, or share/d-files once installed.
private string assetDir()
{
    const programDir = thisExePath.dirName, installed = buildNormalizedPath(programDir, "../share/d-files");
    return installed.exists ? installed : buildNormalizedPath(programDir, "..");
}

unittest
{
    import std.exception : assertThrown;

    string[string] none;
    assert(readSettings(parseJSON("{}"), none) == Settings.init);
    // The shipped file must not change a default by accident
    assert(readSettings(parseYaml(import("default.yaml")), none) == Settings.init);
    auto s = readSettings(parseYaml("port: 9000\nmode: server\nbind: \"0.0.0.0\"\n"), ["DFILES_PORT": "9001"]);
    assert(s.port == 9001 && s.bind == "0.0.0.0" && s.mode == Mode.server);
    assertThrown(readSettings(parseJSON("{}"), ["DFILES_PORT": "99999"]));

    assertThrown(complete(s, none)); // network without HTTPS
    s.behindTlsProxy = true;
    assert(complete(s, none).secure);
    s.tlsCert = "only.pem";
    assertThrown(complete(s, none));
    s.mode = Mode.desktop;
    s = complete(s, ["HOME": "/home/x"]);
    assert(s.isLocal && s.root == "/home/x" && !s.secure);
}
