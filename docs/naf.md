# NAF v4 description

| View | Content |
|---|---|
| C1 Capability Taxonomy | Manage files, search, preview, read and edit comics, edit text, manage users, provide an API |
| C3 Capability Dependencies | Everything except the health check requires a session or a token; managing users requires the role admin or root and a session |
| S1 Service Taxonomy | Web interface, JSON API, desktop window |
| S3 Service Interfaces | See [api.md](api.md) |
| L4 Logical Activities | See the desktop start in [uml.md](uml.md) |
| L7 Information Model | `User`, `LoginSession`, `ApiToken`, `FileEntry` |
| P1 Resource Types | D, vibe.d 0.10.7, OpenSSL, uim-foundation, Tabler, libwebview (desktop), optional programs named in the README |
| P2 Resource Structure | One process. Server: `data` with `users.json`, `tokens.json`, `audit.log`, `tenants/`. Desktop: no data of its own |
| P3 Resource Connectivity | HTTP on 127.0.0.1; from the network only with HTTPS; no outgoing connections |
