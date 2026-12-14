# Koe

**声** — *voice*  
Pipe text through a language model from the command line. C17 executable (`koe`).

Requires: Irodori >= v0.3.0, libcurl (system library, not a Foundation repo; `KOE_WITH_CURL` unset (the default) uses libcurl when found, and without it configure still succeeds but `koe` is built with no transport and exits 5 on network commands; an explicit `-DKOE_WITH_CURL=ON` fails configure when libcurl is not found, and `-DKOE_WITH_CURL=OFF` forces no transport). From M2 also Shiori >= v0.2.0 (TBD: not released yet); optional: Chakai >= v0.3.1 (not yet released) and Ishidatami >= v0.3.0 (interactive chat target), Kiroku (TBD). See [docs/relations.md](docs/relations.md#requires).

## Status

Documentation baseline only: there is no code, no `CMakeLists.txt` and no tests yet. Everything
below is a plan, marked experimental. See [docs/milestones.md](docs/milestones.md) (M0 -> v0.1.0).

Planned usage (the grammar is specified in [docs/contract.md](docs/contract.md#cli-grammar)):

```text
koe [PROMPT...] [--model M] [--endpoint URL] [--system TEXT] [--no-stream] [--raw] [--config FILE]
koe --help | --version
```

```text
koe "Explain this error in one sentence" < build.log
koe "Write a commit message for this change" < changes.patch > msg.txt
koe --model small-1 --system "Answer in French." "What is a pipe?"
```

`koe` reads the prompt from the arguments and/or stdin, sends it to a configurable
chat-completion style JSON-over-HTTPS API (endpoint, model and key come from the config file
and the environment), and writes the answer to stdout: raw text when stdout is a pipe or file,
styled markdown when it is a terminal (M2). Diagnostics go to stderr. The API key is never
taken from the command line and never logged; model output is untrusted text and is
sanitized before it reaches a terminal (see [docs/security.md](docs/security.md)).

Exit codes: `0` ok, `1` API error, `2` usage error (also a plain `http://` endpoint that is not
loopback), `3` network or TLS error, `4` config or secret error, `5` built without an HTTP
transport, `130` interrupted. Plain `http://` is accepted only for a loopback host.

Build and test (planned, Linux, Podman; there is no `CMakeLists.txt` yet, so this does not run today):

```powershell
podman build -t koe-dev -f Containerfile .
podman run --rm -v "${PWD}:/work/Koe" -w /work/Koe koe-dev bash -c "cmake -S . -B /tmp/b -G Ninja -DKOE_WARNINGS_AS_ERRORS=ON && cmake --build /tmp/b && ctest --test-dir /tmp/b --output-on-failure"
```

## Documentation

All project documentation lives in [`docs/`](docs/).

| Doc | What it covers |
|-----|----------------|
| [docs/overview.md](docs/overview.md) | What the project is, in/out of scope, summary |
| [docs/architecture.md](docs/architecture.md) | Suggested layout, pipeline, module sketch, design decisions and tradeoffs |
| [docs/contract.md](docs/contract.md) | CLI grammar, exit codes, stdout/stderr rules, versioning, stability |
| [docs/relations.md](docs/relations.md) | Requires table, place in the stack and relation to other packages |
| [docs/tech-stack.md](docs/tech-stack.md) | Language (C17), build, HTTP/TLS, JSON and platform choices |
| [docs/milestones.md](docs/milestones.md) | Milestones M0-M3 and success metrics |
| [docs/roadmap.md](docs/roadmap.md) | Backlog of features beyond M3 (not a commitment) |
| [docs/security.md](docs/security.md) | Secrets, TLS, untrusted model output, limits, threat notes (read first) |
| [docs/development.md](docs/development.md) | Build, test and run locally (Podman and native gcc), dependencies, standalone mode and fakes |

## Root files

- `CHANGELOG.md` - release notes
- `CONTRIBUTING.md` - rules: compile and test before pushing; at least 5 unit tests per feature (read it before contributing)
- `Containerfile` - Linux gcc build/test image with libcurl headers (Podman or Docker)
- `.gitignore`
- Planned with the first code: `CMakeLists.txt`, `cmake/Dependencies.cmake`, `include/`, `src/`, `tests/`

## How to reference these docs

- **Inside this repo:** use relative links, e.g. `[architecture](docs/architecture.md)` from the root, or `[relations](relations.md)` between docs.
- **To a section:** append the heading anchor, e.g. `docs/milestones.md#milestones`.
- **From another project:** use plain text `Koe/docs/<doc>.md` or the GitHub URL `https://github.com/Skpow1234/Koe/blob/main/docs/<doc>.md`. Repos are independent; the sibling-folder layout (`Foundation/`) is only a local convenience.
- **In chat or commits:** use the short form `Koe/docs/<doc>.md` (for example `Koe/docs/security.md`).

## Tech stack at a glance

C17, CMake, libcurl as a system dependency for HTTPS, a small bounded JSON parser/writer of
its own. See [docs/tech-stack.md](docs/tech-stack.md) for details.

Build and run: [docs/development.md](docs/development.md) (Podman `Containerfile` included).
