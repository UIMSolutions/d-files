module uim.dfiles.ports.services.audit;

/// Record of logins and account changes.
interface Audit
{
    void record(string event, string actor, string subject);
}
