module uim.dfiles.presentation.cli.options;

import std.getopt : defaultGetoptPrinter, getopt;
import uim.dfiles.infrastructure.configuration.settings;

/// Applies the command line to `s`. Returns false if only help was requested.
bool applyOptions(string[] args, ref Settings s, out bool browser)
{
    auto parsed = getopt(args,
        "mode", "desktop (default) or server", &s.mode,
        "port", "Port; default is any free port (desktop) or 8080 (server)", &s.port,
        "root", "Desktop: directory to show (default: home directory)", &s.root,
        "browser", "Desktop: use the default browser instead of a window", &browser,
        "bind", "Server: address to listen on; others than 127.0.0.1 need HTTPS", &s.bind,
        "data", "Server: directory for accounts and files", &s.dataDir,
        "cert", "Server: TLS certificate chain (PEM)", &s.tlsCert,
        "key", "Server: TLS private key (PEM)", &s.tlsKey);
    if (parsed.helpWanted)
    {
        defaultGetoptPrinter("Usage: d-files [options]\n", parsed.options);
        return false;
    }
    if (args.length > 1) throw new Exception("unexpected argument: " ~ args[1]);
    return true;
}

unittest
{
    import std.exception : assertThrown;

    Settings s;
    bool browser;
    assert(applyOptions(["d-files", "--mode=server", "--port=81"], s, browser));
    assert(s.mode == Mode.server && s.port == 81 && !browser);
    assertThrown(applyOptions(["d-files", "other"], s, browser));
}
