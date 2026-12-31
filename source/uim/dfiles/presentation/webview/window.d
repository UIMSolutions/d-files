module uim.dfiles.presentation.webview.window;

import core.sys.posix.dlfcn : dlerror, dlopen, dlsym, RTLD_NOW;
import std.string : fromStringz, toStringz;

/// Desktop window. libwebview is loaded at run time, so servers need neither it nor GTK.
final class Window
{
    private extern (C) nothrow
    {
        void* function(int, void*) create;
        int function(void*, const char*) setTitle;
        int function(void*, int, int, int) setSize;
        int function(void*, const char*) navigate;
        int function(void*) runLoop;
        int function(void*) destroy_;
    }
    private void* handle;

    this(string title, int width, int height)
    {
        void* library;
        foreach (name; ["libwebview.so", "libwebview.so.0", "/usr/local/lib/libwebview.so"])
            if ((library = dlopen(name.toStringz, RTLD_NOW)) !is null) break;
        if (library is null)
            throw new Exception("desktop mode needs libwebview (or use --browser): " ~ dlerror().fromStringz.idup);

        load(library, "webview_create", create);
        load(library, "webview_set_title", setTitle);
        load(library, "webview_set_size", setSize);
        load(library, "webview_navigate", navigate);
        load(library, "webview_run", runLoop);
        load(library, "webview_destroy", destroy_);

        handle = create(0, null);
        if (handle is null) throw new Exception("cannot open a window; is a display available?");
        setTitle(handle, title.toStringz);
        setSize(handle, width, height, 0);
    }

    /// Blocks until the window is closed. Call from the main thread.
    void show(string url)
    {
        navigate(handle, url.toStringz);
        runLoop(handle);
    }

    void dispose()
    {
        if (handle !is null) destroy_(handle);
        handle = null;
    }

    private static void load(F)(void* library, string name, ref F target)
    {
        target = cast(F) dlsym(library, name.toStringz);
        if (target is null) throw new Exception("libwebview has no " ~ name);
    }
}
