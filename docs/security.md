# Koe - Security

Koe handles an API key, sends possibly sensitive text to a remote endpoint, and prints text it
did not write to a terminal. Security is a first-class requirement, not a later milestone: the
rules below apply from M0, and M3 adds hardening and fuzzing. Nothing is implemented yet; this
page is the specification the code must meet.

## Summary of the rules

1. The API key is **never** a command-line argument, never written to a file by Koe, never in
   a log, never in an error message, and is wiped from Koe's own buffers after use.
2. TLS certificate and host-name verification are **always on**. There is no "insecure" flag.
   Plain `http://` exists only for a loopback host, checked on the address actually connected to.
3. Model output is **untrusted text**: it is sanitized before it reaches a terminal or a pipe
   and it is **never executed**.
4. Everything is bounded: prompt, response, SSE lines, JSON depth, strings, time. Hitting a
   limit is an error, not a truncation.
5. Koe sends the prompt to the endpoint the user configured, and to nowhere else.

---

## Assets and threats

| Asset | Threat | Mitigation |
|-------|--------|------------|
| API key | Leaks via argv (visible in the process list and shell history) | No `--api-key`; key from environment or key file only |
| API key | Leaks via logs, error messages, verbose transport traces, crash reports | Never logged; transport trace/verbose output is never enabled; error text built without it; optional Kiroku redaction |
| API key | Key file readable by other users | `0600` check (below); refuse otherwise |
| API key | Sent to the wrong host | Fixed endpoint from config; **redirects are not followed**; no userinfo in URLs |
| API key, prompt | Sent in clear text to a non-loopback host that looks like loopback (`http://127.0.0.1@evil`, `localhost.evil.com`, a hostname that resolves to 127.0.0.1 only for a moment, DNS rebinding, IPv4-mapped IPv6, decimal / octal / hex address forms, trailing dots) | Strict URL parser, canonical-literal and exact-name rules, and a check of the **address actually connected to** (see [Transport](#transport)) |
| API key | Remains in memory / core dumps | Wipe own copies; disable core dumps for the process where the platform allows (open item) |
| Prompt text (may be a file, a log, source code) | Sent to a host the user did not intend | Endpoint is explicit, no built-in default; the docs state that the whole prompt leaves the machine |
| Prompt text | Written to disk | Koe writes no prompt to disk except the history file of `koe chat` (M2): `0600`, opt-out, documented |
| Terminal | Model output carrying escape sequences (cursor movement, title change, clipboard-write sequences, colour spoofing, hiding text) | Sanitizer, see [Untrusted output](#untrusted-output) |
| User's shell | Model output suggesting commands that get executed | Koe never executes anything; backlog suggestion mode needs an explicit confirm and still never auto-runs |
| Answer integrity | Man-in-the-middle altering the answer | Verified TLS; no plain HTTP except to loopback; no redirects, so no https -> http downgrade |
| Availability | Endless or huge response, slow-drip connection, stalled TLS | Size caps, connect/total/idle timeouts, cancel on Ctrl+C |
| Parsers | Malformed JSON or SSE crashing or exhausting memory | Bounded own parsers, fuzzed in M3 |
| Input via stdin | Prompt injection: data piped in contains instructions aimed at the model | Out of Koe's control; mitigated by treating the answer as untrusted and never acting on it |

---

## Secrets

- **Sources, in order:** `KOE_API_KEY`, then the file named by `KOE_API_KEY_FILE` (or the
  `api_key_file` config key). There is no flag and no config key holding the key itself; a
  config file containing `api_key` is rejected.
- **Key file permission check (POSIX):** after `open` (not before, to avoid a race) `fstat`
  must show a regular file, owned by the current user, with no group or other permission bits
  (mode `0600`, or `0400`). Symlinks are followed only to a file that passes the same check.
  A failure is exit 4 naming the path and the needed mode, never the contents. Windows: the
  ACL check is an open item; until it exists Koe warns once on stderr and relies on the
  environment variable.
- **Environment caveat:** environment variables are visible to the same user (and to root) in
  `/proc/<pid>/environ` and are inherited by child processes. A key file is preferred for
  shared machines; Koe starts no child processes.
- **Handling in memory:** the key is read into one fixed buffer, copied once into the request
  header, and the buffer is wiped with a function the compiler may not optimize away
  (`explicit_bzero` / `memset_s` where available, a volatile loop otherwise) as soon as the
  request headers are built. Honest limit: the HTTP library keeps its own copy of header
  strings until the request is finished; Koe frees it as soon as possible but cannot wipe the
  library's memory. Swap and core files are out of scope unless the platform offers a cheap
  option (open item: disable core dumps for the process, `mlock` the key page).
- **Never logged:** the key does not appear in stderr, in the history file, in a verbose trace
  (the transport's verbose/debug output stays off, always) or in test output. If Kiroku is used
  (`KOE_WITH_KIROKU`), it is configured with redaction for the key and for `Authorization`
  header values as a second line of defence, not the first.
- **Test keys:** tests use obvious fake strings; CI never holds a real key ([CONTRIBUTING.md](../CONTRIBUTING.md)).

---

## Transport

- **TLS verification is mandatory:** peer certificate chain and host name are verified against
  the system trust store (an extra CA file may be configured). There is no `--insecure`; a
  verification failure is exit 3 with the reason class (expired, unknown issuer, name mismatch),
  never a prompt to continue.
- **HTTPS, with one decided exception: loopback `http://`** (local models, and the loopback fake
  server in the integration tests, which therefore need no test-only switch). No key should ever
  cross a real network in clear text, so plain `http://` is allowed **only** when both hold:
  1. **The URL names loopback, strictly.** The host is a literal in 127.0.0.0/8 written as four
     canonical decimal parts, the literal `::1` (in brackets), or exactly `localhost` (ASCII,
     case-insensitive). Everything else is not loopback by name: other names that merely resolve
     to loopback (`localhost.evil.com`, `loopback.example.com`), a trailing dot (`localhost.`,
     `127.0.0.1.`), short / decimal / octal / hex IPv4 forms (`127.1`, `2130706433`, `0177.0.0.1`,
     `0x7f.0.0.1`), IPv4-mapped IPv6 (`[::ffff:127.0.0.1]`), IPv6 zone ids, an empty or
     out-of-range port, and userinfo. The host is taken from a strict parser of Koe's own, never from a
     permissive `inet_aton`-style routine, and a URL with userinfo is refused first (exit 4),
     so `http://127.0.0.1@evil` can never be read as host `127.0.0.1`.
  2. **The address actually used is loopback.** The name is resolved and the transport checks the
     address it is about to connect to (every candidate, the connected peer, not just the
     string); a `localhost` that resolves to anything outside 127.0.0.0/8 or `::1`, or an answer
     that changes between the check and the connect (DNS rebinding), makes the request fail
     (exit 2, like any refused `http://`) **before** any byte or key is sent. A proxy is never used for a plain-http request.
  Any other `http://` is refused with **exit 2** and a clear message, whether or not a key is
  configured. The API key is never sent over plain http except to a loopback address.
- **No redirects followed:** a redirect would carry the bearer credential to another host, or
  downgrade https to http. A 3xx answer is an API error (exit 1) naming the status.
- **No userinfo** (`user:pass@host`) in the endpoint URL (exit 4).
- **Proxies:** the HTTP library honours the standard proxy environment variables by default;
  a proxy sees the destination and, for plain HTTP, the key, which is why a plain-http request
  never goes through one (above). Whether Koe disables proxies for https or documents them is an
  open item.
- **No telemetry, no update check, no extra requests:** Koe contacts only the configured
  endpoint, once per question.
- **Never implement TLS ourselves.** The library is the system's; Koe does not vendor or patch
  it ([architecture.md](architecture.md#http-and-tls)).

---

## Untrusted output

Everything that comes back from the endpoint - answer text, error messages, header values - is
attacker-controlled data (a compromised or misconfigured endpoint, a model fed hostile input,
or a prompt injected through stdin).

- **Sanitizer:** applied to every byte that goes to stdout and to every server-provided string
  that goes to stderr: ESC (so no CSI, OSC, DCS, APC or other sequence), all other C0 controls
  except newline and tab, DEL, C1 controls (U+0080..U+009F, and their raw 8-bit forms), and `CR`
  (it could overwrite a line already shown) are removed or replaced by a visible marker; invalid
  UTF-8 becomes U+FFFD. It is a streaming state machine, so an escape or a multi-byte character
  split across two network chunks is handled the same as in one piece.
- **Applies to pipes too:** a pipe is often read by a terminal at the other end (`| cat`), so
  there is no "raw bytes" bypass in 0.x. `--raw` only means "do not render markdown".
- **Rendering (M2):** styling on a terminal is produced by Shiori/Irodori from the markdown
  structure, never copied from model bytes. Link targets are shown as text, never as terminal
  hyperlink sequences containing unsanitized data.
- **Never executed:** Koe does not run, `eval`, or write to a shell anything the model returns,
  and does not open URLs from it. The backlog "suggest a shell command" mode would print the
  command and ask for an explicit confirmation, and even then hand the command to the user
  rather than running it silently.
- **Prompt injection:** text piped into `koe` (a web page, a log, an email) can contain
  instructions that steer the model. Koe cannot detect this. The defence is structural: the
  answer is just text that a human or a script must choose to act on; Koe has no tools, no file
  access and no side effects driven by the answer (tool/function calling stays an open question
  in [roadmap.md](roadmap.md) precisely for this reason).
- **Error text from the server** is shown truncated (first 200 bytes proposed) and sanitized.

---

## Limits

Bounded memory and time, all from one limits table in the code. Defaults below are proposals to
be validated in M3; each limit that is hit produces a specific error.

| Limit | Proposed default | On hit |
|-------|------------------|--------|
| Prompt (args + stdin) | 1 MiB | exit 2, not truncated |
| Non-stream response body | 4 MiB | exit 3 (aborted), message |
| Streamed answer total | 4 MiB (output is not buffered, the cap counts bytes) | stop, exit 3 |
| One SSE line | 64 KiB | abort, exit 3 |
| JSON nesting depth | 32 | abort, exit 1 (bad protocol) |
| JSON string length | 1 MiB | abort, exit 1 |
| Connect timeout | 10 s | exit 3 |
| Total time, non-streaming | 120 s | exit 3 |
| Idle time between bytes, streaming | 60 s | exit 3 |
| Retries (M3) | 2, connect errors and 429/5xx before any output, with backoff | then the final error |
| Config file size | 64 KiB | exit 4 |
| Header line / error message shown | 200 bytes | truncated with `...` |

---

## History file (M2)

`koe chat` may store the conversation. The file is created `0600` in a user-owned directory,
never world-readable, contains prompts and answers (so possibly sensitive stdin data) and never
the key; its size is capped; it can be disabled and its location overridden. Format and
location: open item in [contract.md](contract.md#open-items).

---

## Out of scope (stated honestly)

- Protecting against a malicious local user with the same account (they can read the
  environment, the key file and process memory).
- The security of the remote endpoint and of the model, and what it does with the prompt.
- Guaranteeing that no secret remains in memory (see the library-copy limit above).
- Detecting prompt injection or harmful content in answers.

---

## Reporting

Until a security contact exists, open a GitHub issue **without** secrets or exploit details and
ask for a private channel.
