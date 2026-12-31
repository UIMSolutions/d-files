module uim.dfiles.ports.usecases.files_usecase;

import uim.dfiles.application.dtos.file_dtos;
import uim.dfiles.domain.entities.user;
import uim.dfiles.domain.types.search_filter;
import uim.dfiles.ports.storages.file_storage : FileSink;

interface FilesUseCase
{
    EntryDto[] list(User user, string path);
    SearchResult search(User user, string path, SearchFilter filter);
    InfoDto info(User user, string path);
    void create(User user, string path, bool directory);
    FileSink upload(User user, string path);
    void remove(User user, string path);
    void transfer(User user, string from, string to, bool move);
    TextDto readText(User user, string path);
    /// Returns the new version.
    string saveText(User user, string path, string version_, string content);
    /// Real path of an existing file.
    string download(User user, string path);
}

interface PreviewUseCase
{
    Preview preview(User user, string path);
}

interface ComicsUseCase
{
    string[] pages(User user, string path);
    Preview page(User user, string path, string name);
    /// Returns the path of the changed comic. A CBR stays as it is and gets a CBZ next to it.
    string removePage(User user, string path, string name);
}
