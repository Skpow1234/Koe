# Koe - Tech stack

## Tech stack

| Choice | Recommendation |
|--------|----------------|
| Language | **C17** |
| Build | CMake; executable `koe` over an internal static library `koe_core`; Foundation upstreams fetched by tag via FetchContent (see [development.md](development.md#dependencies)) |
| Deps | Foundation repos fetched by git tag via CMake FetchContent (`cmake/Dependencies.cmake`, planned); libcurl is a **system** library found with `find_package(CURL)` (option `KOE_WITH_CURL`: unset = AUTO, so without libcurl the `koe` binary has no transport and exits 5; explicit ON = required, configure fails without libcurl; OFF = no transport); see [development.md](development.md#dependencies) |
| HTTP / TLS | System libcurl behind a small transport interface (used by default when found); https always verified, plain `http://` only to loopback (checked on the connected address); own TLS is out of the question; see [architecture.md](architecture.md#http-and-tls) |
| JSON | Own small bounded parser/writer (decided); see [architecture.md](architecture.md#json) |
| Streaming | Server-sent events (SSE) over the HTTPS response, own chunk-safe parser |
| Provider API | Chat-completion style JSON over HTTPS with a configurable endpoint, behind a small vtable |
| Config | Own parser for a TOML-subset file + environment + flags (format is an open item) |
| Secrets | Environment variable or key file with `0600` check; never argv; never logged |
| Containers | Podman (Linux gcc image with libcurl headers via `Containerfile`); see [development.md](development.md) |
| Platforms | Linux first (Podman image); native Windows (MinGW gcc / MSVC) planned, unverified; macOS not targeted yet |
| Pack | One binary, subcommand `chat` from M2 |
| Test | CTest labels `unit` (fakes, no network, no terminal) and `integration` (real transport against a loopback fake server, pty scenarios); fuzz targets for JSON/SSE/sanitizer/config in M3 |
| Requires | See [relations.md#requires](relations.md#requires) |

Text encoding: UTF-8 everywhere (prompts, config, JSON, history); invalid UTF-8 is rejected on
input and replaced on output.
