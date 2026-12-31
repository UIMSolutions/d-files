# d-files

File manager with previews, in two modes: a desktop window for the current user, and a server with login, users and tenants. Built with vibe.d and Tabler in clean hexagonal architecture.

It previews PDF, images, HTML, Markdown, text, SQLite, Office/Visio and PlantUML, reads and edits comics (CBZ, CBR), edits text, and searches names and contents. The interface is available in the official national languages of all NATO members and in Japanese (30 languages).

## Build

Needs a D compiler, dub and OpenSSL's development files.

    dub build
    dub test

`scripts/fetch-vendor.sh` fetches Tabler's CSS again (needs npm).

## Desktop

    ./build/d-files                      # window showing your home directory
    ./build/d-files --root=/some/path
    ./build/d-files --browser            # default browser instead of a window

The window needs [libwebview](https://github.com/webview/webview) with WebKitGTK; it is loaded at run time, so servers do without it. The service listens on a free local port. The start address contains a key that works once, so other users of the computer cannot get at your files.

### Flatpak (optional)

    scripts/install-flatpak.sh           # builds and installs for the current user
    flatpak run org.uim.dfiles
    flatpak uninstall --user org.uim.dfiles

It can access your home directory and has no network access. The external programs listed below are not available inside it.

## Server

    DFILES_ADMIN_PASSWORD='at least 12 characters' ./build/d-files --mode=server

The variable is needed on the first start only and creates the user `root`. Then open <http://127.0.0.1:8080>.

- `root` manages all users, an `admin` those of their own tenant.
- All users of a tenant share the files in `data/tenants/<tenant>`. A tenant comes into being with its first user.
- `data/users.json` of version 0.1 still works; passwords get a stronger hash at the next login.

Access from the network requires HTTPS, either directly:

    ./build/d-files --mode=server --bind=0.0.0.0 --cert=cert.pem --key=key.pem

or through a reverse proxy with `DFILES_BEHIND_TLS_PROXY=true`. The proxy must set `X-Forwarded-For`, and nobody else may reach the port.

## Configuration

`config/default.yaml` < environment < command line (`--help`). `DFILES_CONFIG` names another YAML or JSON file.

| Variable | Default | Meaning |
|---|---|---|
| `DFILES_MODE` | `desktop` | `desktop` or `server` |
| `DFILES_PORT` | `0` | 0 = any free port on the desktop, 8080 on a server |
| `DFILES_ROOT` | home directory | Desktop: directory to show |
| `DFILES_BIND` | `127.0.0.1` | Server: address to listen on |
| `DFILES_DATA_DIR` | `data` | Server: accounts, tokens, `audit.log`, files |
| `DFILES_TLS_CERT`, `DFILES_TLS_KEY` | | Server: PEM files |
| `DFILES_BEHIND_TLS_PROXY` | `false` | Server: a reverse proxy provides HTTPS |
| `DFILES_OFFICE_PREVIEW` | `false` | Server: see below |
| `DFILES_UPLOAD_MB` | `1024` | Largest upload |
| `DFILES_PUBLIC_DIR` | next to the program | Static files |
| `DFILES_ADMIN_PASSWORD` | | Server: first start only |

Version 0.1 called three of these `ADMIN_PASSWORD`, `BIND` and `OFFICE_PREVIEW`. The old names no longer have an effect.

## Optional programs

| Program | For |
|---|---|
| LibreOffice (`soffice`) | Office and Visio preview |
| `sqlite3` 3.37 or later | SQLite preview |
| `plantuml` 1.2020.11 or later | PlantUML preview |
| `pdftotext` (poppler-utils) | Search in PDF files |
| `bsdtar` (libarchive) | Comics in RAR format |

On a server the Office preview is off: a prepared document can make LibreOffice include other files or network addresses. Set `DFILES_OFFICE_PREVIEW=true` only if the service is isolated, in a container without network access and with one instance per tenant.

## API

JSON under `/api/v1`; see [docs/api.md](docs/api.md). Create an API token under "My account", then:

    curl -H "Authorization: Bearer $TOKEN" 'http://127.0.0.1:8080/api/v1/files?path='

## Architecture

`presentation` → `ports` ← `application` → `domain`. `persistence` and `infrastructure` implement driven ports. `source/app.d` wires everything. Code is under `source/uim/dfiles/`; see [docs/uml.md](docs/uml.md) and [docs/naf.md](docs/naf.md).

To add a language, add `public/i18n/<code>.json` with the keys of `en.json` and name it in `languages.json` and `tests/languages_test.d`.
