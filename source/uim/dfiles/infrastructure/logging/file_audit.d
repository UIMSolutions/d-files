module uim.dfiles.infrastructure.logging.file_audit;

import std.datetime.systime : Clock;
import std.file : append, exists, mkdirRecurse, setAttributes, write;
import std.path : buildPath;
import vibe.core.log : logError;
import vibe.data.json : serializeToJsonString;
import uim.dfiles.ports.services.audit;

/// audit.log with one JSON object per line.
final class FileAudit : Audit
{
    private struct Line { string time, event, actor, subject; }
    private string path;

    this(string directory)
    {
        mkdirRecurse(directory);
        path = buildPath(directory, "audit.log");
        if (path.exists) return;
        write(path, "");
        version (Posix) setAttributes(path, 384); // 0600
    }

    /// A full disk must not lock everybody out, so errors only go to the program's log.
    void record(string event, string actor, string subject)
    {
        try append(path, serializeToJsonString(Line(Clock.currTime.toUTC.toISOExtString, event, actor, subject)) ~ "\n");
        catch (Exception e) logError("audit log: %s", e.msg);
    }
}

final class NoAudit : Audit
{
    void record(string event, string actor, string subject) {}
}
