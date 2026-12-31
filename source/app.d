module app;

import core.stdc.signal : SIG_IGN, signal;
import core.sync.semaphore : Semaphore;
import core.thread : Thread;
import std.conv : text;
import std.path : buildPath;
import std.process : browse, environment;
import std.stdio : stderr, writeln;
import vibe.core.core : disableDefaultSignalHandlers, exitEventLoop, runEventLoop, runTask;
import vibe.core.sync : createSharedManualEvent;
import vibe.http.server : HTTPListener;
import uim.dfiles.application.usecases.accounts;
import uim.dfiles.application.usecases.manage_files;
import uim.dfiles.application.usecases.preview_files;
import uim.dfiles.application.usecases.read_comics;
import uim.dfiles.domain.entities.user;
import uim.dfiles.domain.enumerations.role;
import uim.dfiles.infrastructure.clients.external_tools;
import uim.dfiles.infrastructure.configuration.settings;
import uim.dfiles.infrastructure.logging.file_audit;
import uim.dfiles.infrastructure.security.pbkdf2_credentials;
import uim.dfiles.infrastructure.workers.worker_background;
import uim.dfiles.persistence.repositories.file_repositories;
import uim.dfiles.persistence.repositories.memory_repositories;
import uim.dfiles.persistence.storages.comic_file_archive;
import uim.dfiles.persistence.storages.disk_file_storage;
import uim.dfiles.ports.storages.file_storage;
import uim.dfiles.ports.usecases.accounts_usecase;
import uim.dfiles.presentation.cli.options;
import uim.dfiles.presentation.http.server;
import uim.dfiles.presentation.webview.window;

/// Composition root: the only place that knows concrete adapters.
int main(string[] args)
{
    try
    {
        const env = environment.toAA;
        auto config = loadSettings(env);
        bool browser;
        if (!applyOptions(args, config, browser)) return 0;
        config = complete(config, env);
        if (config.mode == Mode.server) return runServer(config);
        return browser ? runInBrowser(config) : runInWindow(config);
    }
    catch (Exception e)
    {
        stderr.writeln("d-files: ", e.msg);
        return 1;
    }
}

private int runServer(const Settings config)
{
    version (Posix)
    {
        import core.sys.posix.sys.stat : umask;

        umask(63); // 077: accounts and files are for this service only
    }
    auto users = new FileUserRepository(config.dataDir);
    if (!users.all.length && !config.adminPassword.length)
        throw new Exception("first start: set DFILES_ADMIN_PASSWORD (12 characters or more) for the user root");
    auto background = new WorkerBackground;
    auto accounts = new Accounts(users, new MemorySessionRepository, new FileTokenRepository(config.dataDir),
        new Pbkdf2Credentials(background), new FileAudit(config.dataDir));
    accounts.setUp(config.adminPassword);
    auto listener = startServer(config,
        services(config, accounts, new TenantWorkspaces(buildPath(config.dataDir, "tenants")), background));
    scope (exit) listener.stopListening();
    return runEventLoop();
}

private int runInBrowser(const Settings config)
{
    string url;
    auto listener = startDesktop(config, url);
    scope (exit) listener.stopListening();
    browse(url);
    return runEventLoop();
}

/// GTK needs the main thread, so the service runs in a second one.
private int runInWindow(const Settings config)
{
    auto window = new Window("d-files", 1200, 800);
    scope (exit) window.dispose();

    // They only stop an event loop in the main thread; without them Ctrl+C ends the program
    disableDefaultSignalHandlers();
    version (Posix)
    {
        import core.sys.posix.signal : SIGPIPE;

        signal(SIGPIPE, SIG_IGN); // a dropped connection must not end it
    }
    auto stop = createSharedManualEvent();
    auto ready = new Semaphore;
    string url, error;
    auto service = new Thread({
        HTTPListener listener;
        try listener = startDesktop(config, url);
        catch (Exception e) error = e.msg;
        ready.notify();
        if (error.length) return;

        runTask(() nothrow {
            stop.waitUninterruptible(0);
            exitEventLoop();
        });
        runEventLoop();
        listener.stopListening();
    });
    service.start();
    scope (exit) service.join(); // before the window is disposed of
    ready.wait();
    if (error.length) throw new Exception(error);

    window.show(url);
    stop.emit();
    return 0;
}

/// The operating system has checked the user already. `url` works once and opens their session.
private HTTPListener startDesktop(const Settings config, out string url)
{
    const name = environment.get("USER", environment.get("USERNAME", "desktop"));
    auto users = new MemoryUserRepository;
    users.save(User(name, "local", Role.user));
    auto background = new WorkerBackground;
    auto credentials = new Pbkdf2Credentials(background);
    auto accounts = new Accounts(users, new MemorySessionRepository, new MemoryTokenRepository, credentials,
        new NoAudit, 10L * 365 * 86_400); // there is no login form to come back through
    const key = credentials.randomToken(32);
    auto listener = startServer(config, services(config, accounts, new SingleWorkspace(config.root), background),
        DesktopEntry(key, name));
    url = text("http://127.0.0.1:", listener.bindAddresses[0].port, "/desktop?key=", key);
    return listener;
}

private Services services(const Settings config, AccountsUseCase accounts, Workspaces workspaces,
    WorkerBackground background)
{
    auto tools = new ExternalTools(config.officePreview);
    return Services(accounts, new ManageFiles(workspaces, tools), new PreviewFiles(workspaces, tools),
        new ReadComics(workspaces, new ComicFileArchive), background);
}
