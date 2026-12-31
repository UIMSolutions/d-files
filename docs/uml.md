# UML

## Components

```mermaid
flowchart LR
  Page[public/ web interface] --> FA & AA
  Window[presentation/webview Window] --> Page
  Client[API client] --> FA
  AA[presentation/rest AccountsApi] --> AU([AccountsUseCase]) --- A[Accounts]
  FA[presentation/rest FilesApi] --> FU([FilesUseCase]) --- F[ManageFiles]
  FA --> PU([PreviewUseCase]) --- P[PreviewFiles]
  FA --> CU([ComicsUseCase]) --- C[ReadComics]
  AA & FA --> Access[presentation/http Access] --> AU
  A --> UR([UserRepository]) --- R1[File / Memory]
  A --> TR([TokenRepository]) --- R2[File / Memory]
  A --> SR([SessionRepository]) --- R3[Memory]
  A --> CR([Credentials]) --- PB[Pbkdf2Credentials]
  A --> AD([Audit]) --- FAu[FileAudit / NoAudit]
  F & P & C --> W([Workspaces, FileStorage]) --- D[DiskFileStorage]
  F & P --> T([DocumentTools]) --- E[ExternalTools]
  C --> CA([ComicArchive]) --- CF[ComicFileArchive, ZipReader]
  FA & PB --> B([Background]) --- WB[WorkerBackground]
```

## Domain

```mermaid
classDiagram
  class User { name tenant role salt hash rounds disabled sees() manages() }
  class LoginSession { id user expires }
  class ApiToken { id user label digest readOnly expires }
  class Caller { user session readOnly requireSession() }
  class FileEntry { path directory size modified permissions }
  User ..> Role
  Caller *-- User
  LoginSession ..> User
  ApiToken ..> User
```

## Desktop start

```mermaid
sequenceDiagram
  Main->>Service thread: start on 127.0.0.1, any free port
  Service thread-->>Main: address with one-time key
  Main->>Window: show(address)
  Window->>Service thread: GET /desktop?key=…
  Service thread-->>Window: session cookie, redirect to /
  Note over Window,Service thread: the key is worthless from now on
```

GTK requires the main thread, so the service runs in a second one. Closing the window stops it.

Slow work (listing, search, conversion, password hashing) runs in worker threads, so other requests go on.
