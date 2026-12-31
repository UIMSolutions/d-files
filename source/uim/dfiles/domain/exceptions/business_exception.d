module uim.dfiles.domain.exceptions.business_exception;

/// `msg` is a stable key: the API returns it, the web interface translates `err.<key>`.
class BusinessException : Exception
{
    this(string key) @safe pure nothrow { super(key); }
}

/// Wrong name or password ("login"), or no valid session or token ("session").
final class LoginException : BusinessException
{
    this(string key) @safe pure nothrow { super(key); }
}

final class ThrottledException : BusinessException
{
    this() @safe pure nothrow { super("throttled"); }
}

final class ForbiddenException : BusinessException
{
    this() @safe pure nothrow { super("forbidden"); }
}

final class NotFoundException : BusinessException
{
    this() @safe pure nothrow { super("notFound"); }
}

/// "exists" (name is taken) or "conflict" (changed by someone else).
final class ConflictException : BusinessException
{
    this(string key) @safe pure nothrow { super(key); }
}

/// "invalid" or "password".
final class ValidationException : BusinessException
{
    this(string key = "invalid") @safe pure nothrow { super(key); }
}

/// Too large, damaged, or not a format this operation can handle.
final class UnsupportedException : BusinessException
{
    this() @safe pure nothrow { super("unsupported"); }
}

/// An external program is missing, disabled or failed.
final class ToolException : BusinessException
{
    this() @safe pure nothrow { super("tool"); }
}
