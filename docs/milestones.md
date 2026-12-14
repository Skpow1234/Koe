# Koe - Milestones

## Milestones

| Milestone | Release tag | Requires (upstream) |
|-----------|-------------|---------------------|
| M0 - single request/response | v0.1.0 | Irodori >= v0.3.0; libcurl (system) |
| M1 - streaming | v0.2.0 | Irodori >= v0.3.0; libcurl (system) |
| M2 - rendering + chat | v0.3.0 | Irodori >= v0.3.0, Shiori >= v0.2.0 (TBD: not released); libcurl (system); optional interactive target: Chakai >= v0.3.1 (not yet released), Ishidatami >= v0.3.0 (Kuchi >= v0.2.0 transitive) |
| M3 - hardening | v0.4.0 | as M2; optional Kiroku (TBD) (see [relations.md#requires](relations.md#requires)) |

### M0 - single request/response (release: v0.1.0)
**Goal:** `koe "question"` sends one request to the configured endpoint and prints the complete answer as raw text, with a reliable exit code and the key kept off the command line.

**Deliverables:**
- [ ] CLI parser for the M0 grammar ([contract.md](contract.md#cli-grammar)): `PROMPT...`, `--model`, `--endpoint`, `--system`, `--no-stream`, `--raw`, `--config`, `--help`, `--version`; `--api-key` rejected
- [ ] Prompt from arguments and/or stdin, with the assembly rules and the prompt limit
- [ ] Config file + environment merge; no built-in endpoint or model; missing values exit 4
- [ ] Secret handling: `KOE_API_KEY` or key file with the `0600` check, wipe after the request is built, nothing logged
- [ ] Own bounded JSON writer (request) and parser (response)
- [ ] Provider vtable with the chat-completion style provider
- [ ] Transport interface and the libcurl transport (`koe_http_curl`); TLS verified, no redirects, explicit timeouts
- [ ] `KOE_WITH_CURL` semantics ([contract.md](contract.md#decisions)): unset = AUTO, so without libcurl configure succeeds and `koe` has no transport (exit 5, `koe: built without an HTTP transport`, checked after the command line is parsed and before the config and key are read); explicit `-DKOE_WITH_CURL=ON` without libcurl fails configure with a clear error; `-DKOE_WITH_CURL=OFF` forces no transport
- [ ] Endpoint URL policy: `https://`, or `http://` only to loopback (strict URL parser, check of the resolved / connected address, no proxy), anything else exit 2
- [ ] Streaming sanitizer on the answer; raw output on stdout, diagnostics on stderr
- [ ] Exit codes 0 / 1 / 2 / 3 / 4 / 5 as specified
- [ ] Fakes: `fake_http`, `fake_clock`; loopback fake server for the first integration tests (plain http on `127.0.0.1`, allowed by the loopback rule)

**Verify:** `ctest -L unit` (CLI, config precedence, secret checks, JSON, provider, sanitizer, exit codes with `fake_http`; the hostile-URL table: userinfo `http://127.0.0.1@evil`, `localhost.evil.com`, IPv4-mapped IPv6, decimal / octal / hex IP forms, trailing dots, a `localhost` resolving to a non-loopback address; no network, no libcurl needed); a configure with the option unset on a machine without libcurl succeeds, builds `koe_core`, the unit tests and a no-transport `koe` that exits 5 (usage errors still exit 2 first, and no config or key is read), `-DKOE_WITH_CURL=OFF` gives the same, and an explicit `-DKOE_WITH_CURL=ON` on that machine fails configure with a clear error; `ctest -L integration` (the real binary against the loopback fake server: success, API error, bad TLS/connect, timeout, non-loopback `http://` refused with exit 2 before anything is sent); manual run against a real endpoint is allowed but never part of the tests.

**Requires:** Irodori >= v0.3.0; libcurl (system) for an executable with a transport (without it `koe` exits 5).

### M1 - streaming (release: v0.2.0)
**Goal:** the answer appears incrementally as it is generated and can be cancelled with Ctrl+C.

**Deliverables:**
- [ ] SSE parser (chunk-safe, line cap, end marker) and streaming provider events
- [ ] Incremental, flushed output of sanitized deltas; streaming is the default, `--no-stream` keeps M0 behavior
- [ ] Cancel on Ctrl+C: transfer aborted, partial output kept, exit 130
- [ ] System prompt handling, roles/templates (names to be specified), JSON mode flags
- [ ] Mid-stream failures map to the exit codes (dropped connection -> 3, error event -> 1)

**Verify:** `ctest -L unit` (SSE split at every byte boundary, malformed streams, end-marker handling, cancel flag with `fake_http`); `ctest -L integration` (fake server streams with delays, mid-stream disconnect, SIGINT to the real binary -> 130).

**Requires:** Irodori >= v0.3.0; libcurl (system).

### M2 - rendering + chat (release: v0.3.0)
**Goal:** on a terminal the answer is styled markdown, and `koe chat` offers an interactive session with a history file.

**Deliverables:**
- [ ] Terminal detection; answer rendered through Shiori (styled, wrapped to width) when stdout is a terminal, raw otherwise; `--raw` and `NO_COLOR` honored
- [ ] Decision and implementation for rendering a streamed (partial) answer
- [ ] `koe chat` as optional target `koe_tui` (`KOE_WITH_TUI`, default OFF): input + scrolling viewport (Chakai + Ishidatami), cancel of a running answer
- [ ] Conversation history file (format, `0600`, size cap, opt-out)
- [ ] Without `KOE_WITH_TUI`, `koe chat` exits 2 with a clear message

**Verify:** `ctest -L unit` (rendering choice per tty/pipe, history read/write, chat message flow with `shiori_fake` and `chakai_fake`); `ctest -L integration` (real Shiori on a pty: styled output at several widths; chat session driven through a pty; piped stdin with a controlling terminal if Kuchi access is available).

**Requires:** Irodori >= v0.3.0, Shiori >= v0.2.0 (TBD: not released); libcurl (system); optional: Chakai >= v0.3.1 (not yet released), Ishidatami >= v0.3.0 (Kuchi >= v0.2.0 transitive).

### M3 - hardening (release: v0.4.0)
**Goal:** safe on hostile networks and hostile servers, with the limits proven by tests.

**Deliverables:**
- [ ] TLS verification policy written down and tested (expired, wrong host, unknown issuer, extra CA file, loopback HTTP rule re-tested against the full hostile-URL set from M0 plus a rebinding-style resolver in the fake-server suite)
- [ ] Timeouts and retries with backoff (connect errors and 429/5xx before any output), honoring a rate-limit hint if present
- [ ] Secrets review: wipe paths, no key in any log or trace, core-dump decision, optional Kiroku redaction
- [ ] Bounded memory proven: every limit in [security.md](security.md#limits) has a test and a specific error
- [ ] Fuzz targets with corpora for the JSON parser, SSE parser, sanitizer and config parser; corpus replay runs in `unit`
- [ ] Offline fake-server integration suite covering every exit code and failure mode

**Verify:** `ctest -L unit` (limits, corpus replays); `ctest -L integration` (fake-server suite, sanitizer builds ASan + UBSan); a fuzzing session per target with no crash recorded in the changelog.

**Requires:** as M2; optional Kiroku (TBD).

---

## Suggested start

Guidance, not a requirement: write the normative request/response appendix (the open item in
[contract.md](contract.md#open-items)) and the `fake_http` fake first, so the CLI, config and
secret code can be unit-tested before any network code exists. Shiori is not released yet, so
M2 planning can start but M2 code should wait for a Shiori tag (or pin `main` temporarily, per
the bootstrap rule in [development.md](development.md#dependencies)).

---

## Success metrics

1. `echo text | koe "instruction"` works inside a PowerShell and a POSIX shell script, and the exit code tells API errors, usage, network/TLS and config problems apart.
2. Ctrl+C stops a running answer within a second, leaves the terminal usable and exits 130.
3. The API key never appears in argv, stdout, stderr, a log, a test log or the history file (checked by tests that scan all output).
4. Model output never reaches a terminal with an escape sequence in it (sanitizer tests and fuzzing).
5. Every limit in [security.md](security.md#limits) holds under hostile fake-server input without unbounded memory.
6. `ctest -L unit` passes on a machine with no network and no libcurl installed.
