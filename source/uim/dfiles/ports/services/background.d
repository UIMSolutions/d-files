module uim.dfiles.ports.services.background;

/// Runs slow work without stopping other requests. The caller waits and gets its exceptions.
interface Background
{
    void run(scope void delegate() work);

    final T compute(T)(scope T delegate() work)
    {
        T result;
        run({ result = work(); });
        return result;
    }
}

final class InlineBackground : Background
{
    void run(scope void delegate() work) { work(); }
}
