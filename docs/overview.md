# Koe

**声** — *voice*  
Pipe text through a language model from the command line. C17 executable (`koe`).

**Koe** reads a prompt from its arguments and/or standard input, sends it to a configurable
chat-completion style JSON-over-HTTPS API, and streams the answer to standard output: raw text
when stdout is a pipe or file, styled markdown when it is a terminal. It is a filter in the
Unix sense (text in, text out, meaningful exit codes), keeps the API key out of the command line
and the logs, and treats everything the model says as untrusted text.

---

## What we are building

A single executable, `koe`, that:

1. Builds one chat request from the command line, stdin, a config file and the environment
2. Sends it over HTTPS (system HTTP library, TLS verified) to a **configurable endpoint**
3. Prints the answer on **stdout** (incrementally from M1), diagnostics on **stderr**
4. Uses exit codes intentionally (API error, usage, network/TLS, config/secret, interrupted)
5. Sanitizes model output before it can reach a terminal, and never executes it
6. From M2: renders the answer as styled markdown on a terminal and offers an interactive chat
   session with a history file

Koe is independent and consumable by tag: cloning this repo alone is enough to build and
unit-test it (see [development.md](development.md#standalone-mode)). Upstream requirements:
[relations.md#requires](relations.md#requires).

### Command surface (planned)

| Command | Role | Milestone |
|---------|------|-----------|
| `koe [PROMPT...]` | One request, one answer; prompt from args and/or stdin | M0 (non-streaming), M1 (streaming) |
| `koe --system TEXT`, roles/templates, JSON mode flags | Shape the request | M1 |
| `koe chat` | Interactive session (input + scrolling viewport), history file | M2 |

### In scope

- Prompt from arguments and/or stdin; answer on stdout; a documented exit-code contract
- Endpoint, model and key from config file + environment (never argv for the key)
- Streaming with server-sent events (SSE), cancel on Ctrl+C
- Markdown rendering on a terminal; raw text on a pipe
- Hardening: TLS verification policy, timeouts, retries, bounded memory, fuzzed parsers,
  offline tests against a local fake server

### Out of scope (early)

- Running anything the model suggests (never auto-execute; see [roadmap.md](roadmap.md))
- Hosting or running models locally (only talking to an endpoint, which may be local)
- Implementing TLS ourselves
- A general HTTP client or an agent framework
- Telemetry of any kind

---

## Summary

| Question | Answer |
|----------|--------|
| What is Koe? | **A command-line filter that pipes text through a language model** |
| MVP? | One request/response, raw output, config + env, exit codes (M0) |
| Motto? | Text in, text out, key never leaks |
| Must not? | Put a secret in argv or a log, print raw model escapes, or run model output |
