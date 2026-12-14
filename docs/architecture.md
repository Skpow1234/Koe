# Koe - Architecture

Everything here is a sketch for planning: nothing is implemented, names are not final and no API
is promised ([contract.md](contract.md)). Dependencies: [relations.md#requires](relations.md#requires).

## Suggested layout

```text
Koe/
├── CMakeLists.txt              (planned: not created yet)
├── cmake/
│   └── Dependencies.cmake      (planned: FetchContent pins; libcurl via find_package)
├── include/koe/koe.h           (version macros, exit codes, limits)
├── src/
│   ├── main.c                  (entry: dispatch, signals, exit code)
│   ├── cli.c                   (argv -> options; the grammar in contract.md)
│   ├── config.c                (file + env + flag merge; own small parser)
│   ├── secret.c                (key sources, 0600 check, wipe)
│   ├── prompt.c                (args + stdin -> messages)
│   ├── json.c                  (bounded pull parser + bounded writer)
│   ├── sse.c                   (chunk-safe SSE line/event parser)
│   ├── provider.c              (provider vtable, registry)
│   ├── provider_chat.c         (chat-completion style request/response shape)
│   ├── http.h                  (transport interface: the only network seam)
│   ├── http_curl.c             (libcurl transport; target koe_http_curl)
│   ├── sanitize.c              (streaming sanitizer for untrusted text)
│   ├── output.c                (stdout/stderr writers, raw vs rendered)
│   ├── render.c                (M2: Shiori + Irodori, terminal only)
│   ├── chat.c, history.c       (M2: koe chat on Chakai + Ishidatami; target koe_tui)
│   └── log_kiroku.c            (optional; target koe_kiroku)
├── tests/
│   ├── fakes/                  (fake_http, fake_clock, shiori_fake, chakai_fake, kiroku_fake)
│   ├── fake_server/            (integration: loopback HTTP server used with the real transport)
│   ├── fuzz/                   (M3: JSON, SSE, sanitizer, config targets + corpora)
│   └── ...                     (unit cases, pty scenarios)
├── docs/
├── CHANGELOG.md
├── CONTRIBUTING.md
├── Containerfile
└── .gitignore
```

Targets: `koe_core` (everything above except `main.c`, `http_curl.c`, `chat.c`, `log_kiroku.c`;
links Irodori, later Shiori; **no libcurl header**), `koe_http_curl` (needs libcurl),
`koe` (the executable), `koe_tui` and `koe_kiroku` (optional, OFF by default).

---

## Pipeline

```text
 argv ─┐
 stdin ┼─► cli ─► config + secret ─► prompt ─► provider.build_request ─► json writer
 env  ─┤        (merge, 0600 check)  (messages)                               │
 file ─┘                                                                       ▼
                                                              http transport (vtable)
                                                       curl ◄── real  |  fake_http ◄── unit tests
                                                                               │ status, headers, body chunks
                          ┌────────────────────────────────────────────────────┤
                          ▼ non-stream                                         ▼ stream
                  json parse (whole body)                            sse parser ─► json parse (one event)
                          └───────────────────► answer text / delta ◄──────────┘
                                                      │
                                                sanitizer (streaming)
                                                      │
                                    output: raw text  │  rendered via Shiori (M2, terminal only)
                                                      ▼
                                              stdout   (diagnostics -> stderr, exit code)
```

Control flow is one synchronous loop: the transport calls a write callback with each body
chunk; the callback feeds the SSE parser or the body buffer, the JSON parser extracts text
deltas, the sanitizer cleans them, the output module writes and flushes. SIGINT sets a flag; the
callback (or the progress hook) sees it and aborts the transfer, so cancel needs no threads.

---

## Design decisions

### HTTP and TLS

Options considered:

| Option | For | Against |
|--------|-----|---------|
| **System libcurl** (chosen) | Mature TLS, proxy, IPv6, timeouts, connection reuse; certificate store handled by the platform; widely packaged | A runtime/build dependency outside the Foundation set; large API surface to constrain; keeps its own copy of header strings |
| Own minimal HTTP/1.1 client over a TLS library | Small, fully controlled | Needs a TLS library anyway; chunked encoding, redirects, proxies, timeouts and IPv6 all re-implemented and fuzzed; **writing TLS ourselves is out of the question** |

Decision (libcurl as the transport and the `KOE_WITH_CURL` default are decided; versions are to be confirmed in M0): **libcurl as a system dependency, found by CMake
(`find_package(CURL)`), not fetched and not vendored**. It is isolated behind a small
transport interface (`http.h`: one function that performs a POST and delivers status, headers
and body chunks to callbacks, plus a cancel check). `koe_core` never includes a libcurl header,
so the core and all unit tests build on a machine without libcurl; the unit tier swaps in
`fake_http`. `KOE_WITH_CURL` left unset (documented exception) behaves as AUTO: without
libcurl, configure succeeds and `koe` is built with no transport (exit 5); an explicit
`-DKOE_WITH_CURL=ON` means required and fails configure without libcurl; `-DKOE_WITH_CURL=OFF`
forces no transport ([contract.md](contract.md#decisions)). libcurl settings Koe pins: verification on,
redirects off, HTTPS, plus plain HTTP only to loopback (the transport checks the address it is
about to connect to; a proxy is never used for plain HTTP), no verbose output, signals off
(`CURLOPT_NOSIGNAL`), explicit timeouts.

### JSON

Options: a small own parser/writer vs. a vendored single-header library.

Decision (recorded): **a small own bounded parser and writer** (`json.c`), because the needs
are narrow and the safety properties matter more than generality:

- The **parser** is a pull/token parser with hard limits (depth, string length, total size). It
  does not build a tree: callers ask "give me the string at `choices[0].delta.content`" via a
  small path matcher, so memory use is fixed and independent of input.
- The **writer** appends to a bounded buffer and escapes strings (`"`, `\`, controls,
  invalid UTF-8 rejected), so the request body is built without `sprintf` surprises.
- It handles UTF-8 and `\uXXXX` escapes (including surrogate pairs), rejects raw NUL bytes,
  over-deep nesting and trailing garbage, and is the first fuzz target (M3).
- Tradeoff accepted: more code to own and test than a vendored header, in exchange for no
  allocation surprises, no third-party licence or update burden, and a surface small enough to
  fuzz exhaustively.

### Provider abstraction

A small vtable lets another API shape be added without touching the pipeline:

```c
/* sketch only - not a promised API */
typedef struct koe_provider {
    const char *name;                         /* "chat" in M0 */
    int (*build_request)(const koe_request *in, koe_buf *body, koe_headers *hdrs);
    int (*parse_response)(const char *body, size_t len, koe_answer *out);
    int (*parse_stream_event)(const char *data, size_t len, koe_delta *out); /* text, done, error */
} koe_provider;
```

M0 ships one provider, the chat-completion style JSON shape (a `messages` array of role/content
pairs in, a choices array with message or delta content out, a `[DONE]`-style end marker in
streams; normative details are an open item in [contract.md](contract.md#open-items)). The
provider never sees the transport and never sees the key: headers are added by the request
builder from the secret module.

### Streaming (M1)

SSE is parsed by a chunk-safe state machine (`sse.c`): bytes arrive in arbitrary pieces
(a line, an event or even a UTF-8 character can be split), lines are capped, comments and unknown
fields are ignored, multi-line `data:` joins with newlines, and the end marker finishes the
stream. Each event's data is handed to `provider.parse_stream_event`. Output is written and
flushed per delta. A stream that ends without the end marker is a network error (exit 3), not a
success.

### Rendering and the terminal (M2)

On a terminal, the answer is rendered by Shiori (markdown subset -> styled, wrapped ANSI text)
using Irodori widths; on a pipe it is raw text. Open: streaming a partial markdown document
([contract.md](contract.md#open-items)). The interactive `koe chat` (optional target `koe_tui`)
uses Chakai's program loop and an Ishidatami input + viewport; the model call runs inside that
loop's command mechanism, never blocking input handling. History is a file of messages.

### Secrets and untrusted output

See [security.md](security.md). In the architecture they are two choke points: **one** module
(`secret.c`) ever holds the key, and **one** module (`sanitize.c`) sits between every
untrusted byte and any output. Nothing else touches either, so both are small and testable.

### Fake server

Integration tests run the real transport against a loopback fake HTTP server written in C
(`tests/fake_server/`): scripted status codes, headers, delayed or chunked bodies, SSE streams,
mid-stream disconnects, slow drips, oversized bodies, redirects. It listens on `127.0.0.1` on an
ephemeral port and speaks plain http, which the loopback rule allows (no test-only switch), so it
works in a plain container and no real host is ever contacted. TLS
failure cases need a TLS peer: open item ([development.md](development.md#standalone-mode)).

---

## Best approaches

1. **One network seam.** Everything above the transport interface is deterministic and unit
   tested with `fake_http`; everything below it is one thin file.
2. **Bounded everything.** One limits table; every buffer has a cap and a defined error.
3. **Two choke points** for secrets and for untrusted output.
4. **No threads.** Callbacks plus a signal flag are enough for one request.
5. **Stdout is the product.** Nothing but the answer goes there; tests assert exact bytes.
6. **Fail closed.** Unknown config key, bad permission, TLS error, truncated stream: stop with a
   specific exit code, never guess.

## Tradeoffs

| Choice | Gain | Cost |
|--------|------|------|
| libcurl (system) | TLS and HTTP done right, no TLS code of ours | External dependency, platform packaging (esp. Windows), library keeps a copy of header strings |
| Own JSON | Fixed memory, fuzzable, no licence/update burden | More code to maintain; only the paths we need |
| Provider vtable | Another API shape is a new file | Slight indirection; the first shape may leak into the interface |
| Sanitize always (also on pipes) | No terminal injection through `\| cat` | A script needing exact model bytes cannot get them in 0.x |
| No redirects, no insecure flag | Key cannot be bounced to another host or sent unverified | Some setups (self-signed lab endpoints) need a CA file instead |
| No built-in endpoint/model | No hidden destination, no vendor coupling | First run requires configuration |
