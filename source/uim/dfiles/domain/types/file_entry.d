module uim.dfiles.domain.types.file_entry;

struct FileEntry
{
    string path; /// relative to the workspace, "/" as separator, "" = workspace itself
    bool directory;
    ulong size;
    long modified; /// 100 ns steps, SysTime.stdTime
    uint permissions;
}
