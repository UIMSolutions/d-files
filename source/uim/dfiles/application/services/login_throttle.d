module uim.dfiles.application.services.login_throttle;

import uim.dfiles.domain.exceptions.business_exception;

/// Limits password attempts per key within a fixed time window.
final class LoginThrottle
{
    private enum long seconds = 15 * 60;
    private enum size_t maxKeys = 100_000;

    private struct Window { uint count; long until; }
    private Window[string] windows;

    /// Counts before the password is checked, so parallel attempts cannot slip through.
    void attempt(string key, uint limit, long now)
    {
        auto window = key in windows;
        if (window && window.until <= now) *window = Window(0, now + seconds);
        if (!window)
        {
            if (windows.length >= maxKeys) purge(now);
            if (windows.length >= maxKeys) throw new ThrottledException;
            windows[key] = Window(0, now + seconds);
            window = key in windows;
        }
        if (window.count >= limit) throw new ThrottledException;
        ++window.count;
    }

    /// Takes back one attempt that succeeded.
    void forgive(string key)
    {
        if (auto window = key in windows)
            if (window.count) --window.count;
    }

    void clear(string key) { windows.remove(key); }

    private void purge(long now)
    {
        foreach (key; windows.keys)
            if (windows[key].until <= now) windows.remove(key);
    }
}

unittest
{
    import std.exception : assertThrown;

    auto t = new LoginThrottle;
    t.attempt("a", 2, 0);
    t.attempt("a", 2, 0);
    assertThrown!ThrottledException(t.attempt("a", 2, 1));
    t.attempt("b", 2, 1);
    t.attempt("a", 2, LoginThrottle.seconds);
    t.attempt("a", 2, LoginThrottle.seconds);
    assertThrown!ThrottledException(t.attempt("a", 2, LoginThrottle.seconds));
    t.clear("a");
    t.attempt("a", 2, LoginThrottle.seconds);
}
