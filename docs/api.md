# API

JSON under `/api/v1`. Paths are relative to the workspace and use `/`.

## Authentication

| Method | Use | Rules |
|---|---|---|
| API token, `Authorization: Bearer dfiles_…` | Scripts | Files and comics only, never users, passwords or tokens. Read-only tokens may only send GET. Valid for up to 366 days |
| Session cookie from `POST /session` | Web interface | Valid for 8 hours. Every request that changes something needs `X-Requested-With: d-files` |

Request bodies are `application/json`, except uploads.

## Routes

| Route | Parameters | Result |
|---|---|---|
| `GET /health` | | No login needed |
| `POST /session` | `name`, `password` | Session cookie |
| `DELETE /session` | | Ends the session |
| `GET /me` | | `name`, `tenant`, `role`, `mode` |
| `PUT /me/password` | `current`, `password` | Ends all other sessions |
| `GET /users` | | Users the caller may see |
| `POST /users` | `name`, `password`, `role` (`user`, `admin`), `tenant` (root only) | |
| `PATCH /users/:name` | any of `password`, `role`, `disabled` | Ends the user's sessions; a new password also revokes their tokens |
| `DELETE /users/:name` | | The files of the tenant stay |
| `GET /tokens` | | Own tokens, without the secret |
| `POST /tokens` | `label`, `readOnly`, `days` | `token`, shown only here |
| `DELETE /tokens/:id` | | |
| `GET /files?path=` | | Directory listing |
| `POST /files` | `path`, `dir` | New empty file or directory |
| `DELETE /files?path=` | | Deletes directories with their content |
| `GET /files/search?path=` | `text`, `type`, `minKB`, `maxKB`, `minDays`, `maxDays` | `entries`, `truncated` (after 500 results or 30 seconds) |
| `GET /files/info?path=` | | Metadata |
| `POST /files/transfer` | `from`, `to`, `move` | Copies or moves |
| `GET /files/content?path=` | | Download, supports `Range` |
| `PUT /files/content?path=` | body: the file | Upload; never replaces a file |
| `GET /files/text?path=` | | `content`, `version` (up to 2 MB, UTF-8) |
| `PUT /files/text` | `path`, `version`, `content` | New `version`; 409 if someone else has saved |
| `GET /files/preview?path=` | | PDF, image, HTML or text; other files as a download |
| `GET /comics/pages?path=` | | Names in reading order |
| `GET /comics/page?path=&name=` | | Image |
| `DELETE /comics/page?path=&name=` | | `path` of the changed comic; a CBR gets a CBZ next to it |

Desktop mode has no routes for login, passwords, users and tokens.

## Errors

`{"error": key}`

| Status | Keys |
|---|---|
| 400 | `invalid`, `password` (12 to 1024 characters) |
| 401 | `login` (wrong name or password), `session` (missing or expired) |
| 403 | `forbidden` |
| 404 | `notFound` |
| 409 | `exists`, `conflict` |
| 413, 415 | `unsupported` |
| 429 | `throttled`: 10 attempts per name and address, 100 per address, in 15 minutes |
| 500 | `internal`; details are in the log only |
| 503 | `tool`: an external program is missing, disabled or failed |
