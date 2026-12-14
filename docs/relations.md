# Koe - Relations

## Requires

| Dependency | Kind | Min version | Linked in | Used for |
|------------|------|-------------|-----------|----------|
| Irodori | hard | v0.3.0 (M0; styles and width) | core | width-aware text, styles for diagnostics and the terminal answer, colour degrade |
| Shiori | hard (from M2) | v0.2.0 (TBD: not released yet) | core (from M2) | styled, wrapped markdown rendering of the answer when stdout is a terminal |
| Chakai | optional | v0.3.1 (M2; not yet released, dev pin `main`) | optional target `koe_tui` (option `KOE_WITH_TUI`, default OFF) | interactive `koe chat` program loop |
| Ishidatami | optional | v0.3.0 (M2) | optional target `koe_tui` (option `KOE_WITH_TUI`, default OFF) | chat input widget and scrolling viewport |
| Kuchi | transitive | v0.2.0 (via Chakai v0.3.1) | optional target `koe_tui` | controlling terminal, so stdin/stdout may be pipes while chatting |
| Kiroku | optional | TBD | optional target `koe_kiroku` (option `KOE_WITH_KIROKU`, default OFF) | leveled diagnostics log with secret redaction |
| libcurl | system library; unset default = found-or-skipped (AUTO); explicit `ON` = required | TBD (>= 7.x, set with the transport code) | target `koe_http_curl` (option `KOE_WITH_CURL`: unset default behaves as AUTO, explicit ON requires libcurl, OFF forces no transport) | HTTPS transport (plain http only to loopback); found by CMake, never fetched |

Summary: **Requires Irodori >= v0.3.0 and libcurl (system)**; from M2 also **Shiori >= v0.2.0
(TBD)**. Chakai >= v0.3.1 and Ishidatami >= v0.3.0 (interactive mode only) and Kiroku (TBD)
are optional targets, OFF by default, never needed to build the core.

This table is the only authoritative statement of Koe's dependencies; other docs point here.
Koe fetches the Foundation repos by git tag (see [development.md](development.md#dependencies)).

Notes:

- **libcurl is a system dependency**, not a Foundation repo and not fetched: CMake finds it
  with `find_package(CURL)`. **Decision: `KOE_WITH_CURL` tries libcurl by default**, a documented
  exception to the "optional dependencies default OFF" rule (libcurl is the transport the product
  exists for). Only the **unset default** is lenient: if libcurl is not found, configure
  succeeds, the option behaves as AUTO (status message, `koe_http_curl` not built), the core
  library (`koe_core`: CLI parsing, config, JSON, SSE, sanitizer, request/answer logic) and the
  whole `unit` tier still build and run, so a unit-test machine needs no HTTP library. The
  resulting `koe` executable has **no transport**: every network command exits 5 with
  `koe: built without an HTTP transport`. An **explicit `-DKOE_WITH_CURL=ON` means required**: with
  libcurl not found, configure **fails** with a clear error. `-DKOE_WITH_CURL=OFF` forces the
  no-transport build. Details: [contract.md](contract.md#decisions). Rationale: [architecture.md](architecture.md#http-and-tls).
- **Shiori is not released.** No tag exists, so `SHIORI_TAG` defaults to `main` (temporary,
  bootstrap rule) and the minimum version above is a planning value. Not needed before M2:
  M0 and M1 print raw text and never fetch Shiori. Added to the open items.
- **Chakai / Ishidatami (M2, interactive mode):** the chat session is the only user of
  Chakai (program loop) and Ishidatami (input + viewport). Decision: they live in the optional
  target `koe_tui`, behind `KOE_WITH_TUI` (default OFF). Without it `koe chat` exits 2 with
  "built without the interactive mode"; one-shot use, piping and rendering are unaffected.
- **Kuchi is only transitive.** Koe does not link Kuchi directly. It matters because
  `echo text | koe chat` has stdin as a pipe while the user types on the terminal: this needs
  Kuchi's controlling-terminal open (Kuchi >= v0.2.0) to be reachable through Chakai. Decided:
  Chakai v0.3.1 exposes it (`chakai_run_ex`; not yet released), see
  [contract.md](contract.md#open-items).
- **Irodori v0.3.0** is the minimum that has the styles and width behaviour Koe needs for
  diagnostics and for Shiori's own requirement. Irodori does not depend on Kuchi; if Koe styles
  stderr output itself it maps the colour level on its own (a terminal-or-not check plus
  `NO_COLOR`), Kuchi is not involved for one-shot use.
- **Kiroku** is optional and only for diagnostics (redaction of secrets in log lines). Without it
  Koe writes its own minimal `koe: <message>` lines to stderr. Min version TBD.
- Not dependencies: a JSON library (own bounded parser, see [architecture.md](architecture.md#json)),
  Kogatana (its confirm pattern is described in [roadmap.md](roadmap.md), not linked), Toi
  (a config wizard is backlog, not in this table).
- How these are fetched and pinned: [development.md](development.md#dependencies).

---

## Layering rules

| May depend on | Must not |
|---------------|----------|
| **Irodori** (hard, core); **Shiori** (hard, core from M2); the **system libcurl** only inside `koe_http_curl`. Optional targets only: **Chakai** + **Ishidatami** (`koe_tui`, Kuchi transitive) and **Kiroku** (`koe_kiroku`) | Use Kuchi directly; make an optional dependency required for the core; let `koe_core` include a libcurl header (the transport sits behind a small interface); implement TLS; reference a sibling repo by relative path; let any dependency see an API key |

Koe only knows its upstream (the Requires table). Consumers are informational and never
constrain this repo.

---

## Place in the stack

```text
shell scripts / pipelines / human at a terminal / external scripts (informational)
              │  (run the CLI, read stdout + exit code)
            Koe    ← you are here
     ╱     │      ╲           ╲
 Irodori  Shiori  libcurl    Kiroku?   hard (core): Irodori; Shiori from M2
 (hard)  (M2)    (system)    (opt)     libcurl: system library, not a Foundation repo
             ╲
        Chakai? + Ishidatami?          optional target koe_tui (M2, OFF by default)
                 │
               Kuchi                   transitive only, via Chakai
```

Upstream (what Koe needs): Irodori (hard); Shiori (hard from M2); libcurl (system);
Chakai, Ishidatami, Kiroku (optional). Downstream: shell scripts, CI jobs and future external
apps may run the CLI (informational, not a promise). Consumers: none.

---

## Relation to other packages

| Package | Relationship |
|---------|----------------|
| **Irodori** | Upstream (hard): width, styles, colour degrade |
| **Shiori** | Upstream (hard from M2): markdown rendering of the answer on a terminal |
| **Chakai** | Upstream (optional target `koe_tui`): program loop of `koe chat` |
| **Ishidatami** | Upstream (optional target `koe_tui`): chat input and viewport |
| **Kuchi** | Transitive only, via Chakai: controlling terminal (decided: Chakai v0.3.1) |
| **Kiroku** | Upstream (optional target `koe_kiroku`): diagnostics with redaction |
| **libcurl** | System library (not a Foundation repo): HTTPS transport |
| **Kogatana** | No relationship in the build; the shell-command confirm step in the backlog follows the same confirm-before-act idea (informational) |
| **Toi** | No relationship today; a config wizard form is a backlog idea only |
| **Yomi, Kage, Kura, Enpei, Todomari, Ryouiki** | No relationship |
| external scripts/apps (informational) | May run the Koe CLI from scripts; not required, no promise made |
