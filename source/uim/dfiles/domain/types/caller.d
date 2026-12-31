module uim.dfiles.domain.types.caller;

import uim.dfiles.domain.entities.user;
import uim.dfiles.domain.exceptions.business_exception;

/// Who sends a request, and how they proved it.
struct Caller
{
    User user;
    string session; /// session id; empty for API tokens
    bool readOnly;

    /// Accounts and tokens are out of reach for API tokens, so a leaked one cannot extend itself.
    void requireSession() const @safe pure
    {
        if (!session.length) throw new ForbiddenException;
    }
}
