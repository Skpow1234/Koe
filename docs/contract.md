# Koe - Contract

Koe ships an executable. Its user-facing contract is the **CLI**: flags, the config and
environment inputs, the stdout/stderr contract and exit codes. Nothing here is implemented
yet; every item is a plan and `experimental`. The shared header is an internal detail.

## Public headers

| Header | Purpose | Stability |
|--------|---------|-----------|
| *(none - the CLI is the public surface)* | the `koe` executable: one-shot prompt now, `koe chat` from M2 | `experimental` (see [API stability](#api-stability)) |
| `koe/koe.h` (`include/koe/koe.h`, planned) | Shared code used by the executable and the unit tests: version macros, exit-code enum, limits | `internal` unless docs say otherwise |

Layout and module sketch: [architecture.md](architecture.md). The grammar is specified in
[CLI grammar](#cli-grammar) below.

---

## Versioning

- **0.x policy:** all releases are 0.x until v1.0.0; a minor bump MAY break the CLI, the
  config file format or the history file format.
- **Tag scheme:** M0 -> v0.1.0, M1 -> v0.2.0, M2 -> v0.3.0, M3 -> v0.4.0.
- **Patch releases (0.x.y):** a release that changes no CLI behavior (flags, exit codes,
  stdout/stderr contract, config keys) is a patch bump of the current minor: a dependency bump,
  an internal refactor or a fix. Small additive features that are not milestone deliverables are
  also patch releases; the milestone tags stay reserved.
- **v1.0.0:** success metrics in [milestones.md](milestones.md#success-metrics) are met and the
  contract is declared stable.
- **Version macros:** `KOE_VERSION_MAJOR`, `KOE_VERSION_MINOR`, `KOE_VERSION_PATCH` in
  `koe/koe.h` (checked against `project(VERSION)` at configure time); `koe --version` (alias
  `-V`) prints `koe <major>.<minor>.<patch>` on stdout.
- **Targets:** the executable `koe` (alias `Koe::koe`), installed to `bin/`. The static library
  `koe_core` behind it (everything except `main()` and the network transport, linked by the unit
  tests) is internal: not installed, not exported. Optional internal targets: `koe_http_curl`,
  `koe_tui`, `koe_kiroku`.
- **Pinning:** consumers pin an exact tag (a script or CI pipeline should pin the tag of the Koe
  it installs or builds).
- **Upgrade flow:** tag the upstream first (Irodori, Shiori, ...), then bump the `<DEP>_TAG`
  variables here (`IRODORI_TAG`, `SHIORI_TAG`, ...), then tag Koe.

---

## API stability

| API group | Status | Notes |
|-----------|--------|-------|
| CLI: one-shot `koe [PROMPT...]` with `--model`, `--endpoint`, `--system`, `--no-stream`, `--raw`, `--config`, `--help`, `--version` | `experimental` | M0 (M1 adds streaming and the request-shaping flags). Intent is `stable`; called `experimental` until v1.0.0 |
| CLI: stdout/stderr contract (answer on stdout, diagnostics on stderr) | `experimental` | **stable-intent**: intended to be frozen early |
| CLI: exit codes (0, 1, 2, 3, 4, 130) | `experimental` | **stable-intent**: intended to be frozen early |
| Config file format, search path, environment variable names | `experimental` | Likely to change before v0.2.0 (see Open items) |
| `koe chat` subcommand and its history file | `experimental` | M2; not specified beyond the sketch |
| Request-shaping flags (roles, templates, JSON mode) | `experimental` | M1; names not fixed |
| `koe/koe.h` (version macros, exit codes, limits) | `internal` | Not a supported API |
| Optional targets `koe_tui`, `koe_kiroku` | `experimental` | Behind `KOE_WITH_TUI` / `KOE_WITH_KIROKU`, default OFF; must not change the CLI contract of the core |

---

## CLI grammar

```text
koe [options] [--] [PROMPT...]
koe --help | -h
koe --version | -V
koe chat [options]                  # M2, not part of M0/M1
```

| Option | Meaning |
|--------|---------|
| `PROMPT...` | Zero or more words, joined with single spaces into the instruction. May be empty if stdin supplies the prompt. `--` ends option parsing so a prompt may start with `-`. |
| `--model M`, `--model=M` | Model name sent in the request. Overrides config and environment. At most once. |
| `--endpoint URL`, `--endpoint=URL` | Full URL of the chat-completion style endpoint. Must be `https://` (plain `http://` only for a loopback host, see [security.md](security.md#transport)). No userinfo (`user:pass@`) in the URL. At most once. |
| `--system TEXT`, `--system=TEXT` | System prompt (M0: accepted and sent as the first message; M1: documented together with roles/templates). At most once. |
| `--no-stream` | Wait for the complete answer, then print it. In M0 this is the only mode (accepted, no effect); from M1 streaming is the default. |
| `--raw` | Never render markdown, even on a terminal: print the (sanitized) text. From M2; accepted and a no-op before. |
| `--config FILE`, `--config=FILE` | Config file to use instead of the search path (see [Configuration](#configuration)). A missing file given this way is an error (exit 4). |
| `-h`, `--help` | Print help on stdout, exit 0. |
| `-V`, `--version` | Print `koe <major>.<minor>.<patch>` on stdout, exit 0. |

There is deliberately **no option for the API key**: the key is read from the environment or a
key file only (see [Secrets](#secrets)). `--api-key` is not accepted and is a usage error.

Options are processed left to right; the first error wins, and `--help` seen before an error wins
over later arguments. Values are case-sensitive. Planned later, names not fixed (M1/M2):
`--role`, `--template`, `--json`, `--history FILE`, `koe chat`.

### Prompt assembly

| Arguments | stdin | Result |
|-----------|-------|--------|
| given | terminal or closed | prompt = the words |
| given | pipe/file with data | prompt = words, a blank line, then the stdin text (instruction first, data after) |
| none | pipe/file with data | prompt = the stdin text |
| none | terminal | usage error, exit 2 (Koe does not wait for typing in M0/M1) |
| none | empty pipe | usage error, exit 2 (nothing to send) |

stdin is read to its end before the request is sent, up to the prompt limit (default 1 MiB, a
proposal; a larger input exits 2 with a message, it is never silently truncated). Invalid
UTF-8 in the prompt is rejected (exit 2) rather than guessed at.

### Configuration

Precedence (highest first): command-line flags, environment, config file, built-in defaults.
There is **no built-in default endpoint or model**: if either is missing after merging, Koe
exits 4 and says which one. (Format and path below are a recommendation, not final.)

| Setting | Flag | Environment | Config key | Default |
|---------|------|-------------|------------|---------|
| Endpoint URL | `--endpoint` | `KOE_ENDPOINT` | `endpoint` | none (required) |
| Model | `--model` | `KOE_MODEL` | `model` | none (required) |
| System prompt | `--system` | `KOE_SYSTEM` | `system` | none |
| API key | none | `KOE_API_KEY` | none (never in the config file) | none (no auth header is sent) |
| API key file | none | `KOE_API_KEY_FILE` | `api_key_file` (a path) | none |
| Config file path | `--config` | `KOE_CONFIG` | - | search path below |
| Timeouts, limits | none | none | `connect_timeout`, `timeout`, `idle_timeout`, `max_response_bytes` (M3) | see [security.md](security.md#limits) |

Config file: UTF-8, line-based `key = "value"` (a TOML subset: comments with `#`, strings in
double quotes, integers bare; no tables, no arrays), parsed by Koe's own small parser. Search
path when `--config` and `KOE_CONFIG` are absent (first existing file wins; none is not an
error): POSIX `$XDG_CONFIG_HOME/koe/config.toml`, else `$HOME/.config/koe/config.toml`;
Windows `%APPDATA%\koe\config.toml`. A config file that contains an `api_key` key is rejected
(exit 4): the file holds paths and names, never the secret itself.

### Secrets

The key comes from `KOE_API_KEY`, or else from the file named by `KOE_API_KEY_FILE` /
`api_key_file`. A key file must be a regular file whose mode has no group/other permission bits
on POSIX (`0600`); otherwise exit 4 with the path and the required mode (never the contents).
The key is sent as a bearer credential in the request header, wiped from Koe's own buffers
after the request is built, and never printed or logged. Details and limits of that promise:
[security.md](security.md#secrets).

### Exit codes

| Code | Name | When |
|------|------|------|
| `0` | ok | the answer was received and written; also `--help` / `--version` |
| `1` | API error | the endpoint answered with an HTTP error status or an error object (bad request, auth refused, rate limit, server error) or an `error` event in a stream, or the answer was empty/unparseable at the protocol level |
| `2` | usage | bad command line (unknown option, `--api-key`, missing/duplicate value, nothing to send, prompt over the limit, invalid UTF-8 prompt, `koe chat` in a build without the interactive mode) |
| `3` | network / TLS | cannot resolve or connect, TLS verification failed, timeout, connection dropped before the answer was complete (also mid-stream: the partial answer already written stays written) |
| `4` | config / secret | missing endpoint or model, unreadable or malformed config, key file with unsafe permissions or unreadable, forbidden key in the config, invalid endpoint URL; also stdout cannot be written |
| `130` | interrupted | SIGINT (Ctrl+C) received; partial output already written stays; the process ends cleanly (no signal death) with status 130 |

`1`, `3` and `4` are distinguishable on purpose so a script can retry on `3`, stop on `1`, and
alert on `4`. Exit `0` is never returned for a truncated or failed answer.

### Streams

- **stdout:** exactly the answer text (sanitized, see below) and, for `--help` / `--version`,
  their text. Nothing else: no progress, no banner, no status line, no colour unless rendering
  is on. A final newline is added if the answer does not end with one. If stdout cannot be
  written (closed pipe, full disk) the exit code is `4` and stderr says so.
- **stderr:** diagnostics only, one line each, `koe: <message>`; never the key, never the
  prompt text, never the request body. A server-provided error message is shown truncated and
  sanitized. Redirecting stderr (`2>/dev/null`) is fine.
- **stdin:** read once, to the end, as part of the prompt (see [Prompt assembly](#prompt-assembly)).
- **Raw vs rendered (M2):** if stdout is a terminal, markdown is rendered through Shiori
  (styled, wrapped to the terminal width) unless `--raw`; if stdout is a pipe or file the text
  is written as received (after sanitizing). `NO_COLOR` disables colour in rendering.
- **Sanitizing:** model output is untrusted. Before it reaches stdout - terminal or not - Koe
  removes ESC and every other C0 control except newline and tab, DEL, C1 controls and `CR`, and
  replaces invalid UTF-8 with U+FFFD. There is no flag that disables this in 0.x. Rendered
  styling is produced by Koe/Shiori from the markdown structure, never copied from the model's
  bytes.
- **Interrupt:** SIGINT stops the transfer promptly, flushes what was already received (after
  sanitizing), restores any terminal state, writes `koe: interrupted` on stderr and exits 130.

---

## Conventions

- **Symbol prefix:** `koe_` for any symbol in the shared header and for internal modules.
- **Ownership/lifetime:** each one-shot invocation is: parse -> load config and secret ->
  build request -> send -> print -> wipe and exit. Nothing outlives the process; the only file
  Koe writes is the history file of `koe chat` (M2).
- **Error handling:** exit codes as above. Internal functions return an error enum; messages go
  to stderr from `main` only.
- **Bounded memory:** every buffer has a hard cap from one limits table (prompt, response, SSE
  line, JSON depth and string length); hitting a cap is an error, never a silent truncation.
- **Untrusted data:** prompt text, model output, server error text and header values are data:
  never used as format strings, never executed, sanitized before display.
- **Thread safety:** single-threaded; the SIGINT handler only sets a flag.
- **No hidden global state / console I/O in library code:** only `main` and the output module
  touch stdout/stderr; the parsers do no I/O.
- **Static library only:** source compatibility, no ABI promise.

---

## Compatibility

Works with (mirrors [relations.md#requires](relations.md#requires)):

| Dependency | Kind | Min version |
|------------|------|-------------|
| Irodori | hard | v0.3.0 |
| Shiori | hard (from M2) | v0.2.0 (TBD: not released) |
| Chakai | optional | v0.3.0 (M2) |
| Ishidatami | optional | v0.3.0 (M2) |
| Kuchi | transitive | v0.2.0 (via Chakai; open item) |
| Kiroku | optional | TBD |
| libcurl | optional (system) | TBD |

Per-release notes: see `CHANGELOG.md`.

---

## Open items

Contract-level things NOT yet decided (nothing is resolved yet; this is a baseline):

- **Chat-completion request/response shape:** the exact JSON field names, the streaming event
  framing (SSE `data:` lines, end-of-stream marker) and the error object shape are assumed
  from the common shape of such APIs and must be written down as a normative appendix before M0
  code. Which fields are optional.
- **Config format:** the TOML-subset above vs. a plain `key=value` file; file name
  (`config.toml`); whether a project-local `.koe` file may exist (rejected for now: a repo
  could redirect the endpoint).
- **`KOE_WITH_CURL` default:** the Foundation rule says optional dependencies default OFF, but
  a default build with no HTTP transport produces no `koe` executable. Proposed: ON when
  libcurl is found, OFF otherwise with a clear message; to be confirmed.
- **libcurl minimum version** and which TLS backend is acceptable (the system's).
- **Plain `http://` to loopback:** allowed only for `localhost`/`127.0.0.1`/`::1` and only
  with an explicit setting, or forbidden entirely? Needed for local-model use and for the fake
  server in integration tests (the tests could use a test-only switch).
- **Auth header:** bearer scheme assumed; a configurable header name/scheme is not decided.
- **Prompt limit** (1 MiB), response limit, timeouts and retry counts: proposals in
  [security.md](security.md#limits), to be validated.
- **Final newline and CR:** adding a missing final newline and dropping `CR` are decisions made
  here for scripting; confirm during M0.
- **Windows:** which libcurl package to document, how the key-file permission check is done
  (ACLs vs. skipped with a warning), and terminal detection. Nothing Windows-specific is verified.
- **Streaming + rendering (M2):** Shiori renders a whole document; incremental rendering of a
  partial answer needs either re-rendering the open block or a streaming API in Shiori (TBD).
- **Shiori release:** not released; minimum version `v0.2.0` is a planning value.
- **Kuchi via Chakai (M2):** whether Chakai exposes the controlling-terminal open so
  `echo text | koe chat` works. If not, `koe chat` requires a terminal on stdin.
- **History file (M2):** format (line-delimited JSON assumed), location, `0600`, size cap and
  whether it may contain prompts piped from stdin (privacy).
- **Distinguishing partial output:** whether a mid-stream failure should mark the stdout
  stream in some way (today: no; the exit code is the signal).
- **Kiroku minimum version:** TBD until Kiroku is released.
