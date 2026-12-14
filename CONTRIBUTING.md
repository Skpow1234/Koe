# Contributing to Koe

These rules apply to every change, from humans and AI agents alike. Read this file before contributing.

## Rule 1 - Always compile and test before pushing

Never push code that has not been built and tested locally. CI is a second check,
not a substitute.

Before every `git push` that touches code, build and test on Linux in Podman with
warnings as errors (run from the root of this repo, in PowerShell):

```powershell
podman build -t koe-dev -f Containerfile .
podman run --rm -v "${PWD}:/work/Koe" -w /work/Koe koe-dev bash -c "cmake -S . -B build-linux -G Ninja -DKOE_WARNINGS_AS_ERRORS=ON && cmake --build build-linux && ctest --test-dir build-linux --output-on-failure"
```

- All tests must pass and the build must have **zero warnings**. If either fails, do not push.
- If you test against local checkouts of upstream repos, add the
  `-DFETCHCONTENT_SOURCE_DIR_<DEP>=...` flags from [docs/development.md](docs/development.md).
- If you changed platform-specific code (a Windows or POSIX branch, the transport, or CMake
  logic), also build that platform. Native is best; if the toolchain is missing, at least
  cross-compile. State in the commit message which platforms were **not** run.
- If you changed anything that needs a pseudo-terminal or the loopback fake server, run the
  `integration` tests too (`ctest -L integration`).
- Docs-only changes do not need a build, but tables, links and code fences must stay valid.
- Until `CMakeLists.txt` exists in this repo, there is nothing to build; the rule starts
  applying with the first code.

## Rule 2 - At least 5 unit tests per feature

Every feature ships with **at least 5 unit tests in the same commit**.

- **Feature** = a function or group of functions of an internal module, a CLI flag or
  subcommand, a milestone deliverable, or any user-visible behavior change.
- **Test** = a separate, named test case that checks something different. Five asserts
  inside one test case count as one test.
- Unit tests carry the CTest label `unit`: fast, deterministic, no real terminal and
  **no network, not even loopback**. Use the fakes in `tests/fakes/` for upstream and
  transport behavior (see [docs/development.md](docs/development.md#standalone-mode)).
  `integration` tests are welcome but do **not** count toward the 5.
- Cover a sensible mix, not five copies of the happy path:
  1. normal use,
  2. a boundary or edge case (empty, zero, maximum, exact size, a limit hit),
  3. invalid input or an error path (`NULL`, bad arguments, malformed data),
  4. repeated calls or lifecycle/state (call twice, open then close, reset),
  5. at least one more case specific to the feature (for example partial input split
     across chunks, a different platform branch, or an ordering case).
- **Bug fixes** add at least one regression test that fails without the fix. A regression
  test does not replace the 5 tests required for a new feature.
- Parser fixes (JSON, SSE, sanitizer) also add the offending input to the fuzz corpus once
  fuzz targets exist.
- A milestone checkbox in `docs/milestones.md` may only be ticked once its feature has its 5
  tests and they pass.

## Rule 3 - No real network, no real secrets

- No test, fake, fixture or log line may contact a real host or contain a real API key.
  Tests use the fake HTTP transport (`unit`) or the loopback fake server (`integration`).
- Test keys are obviously fake strings (for example `test-key-not-secret`).
- Never put an API key in argv, in the repo, in a commit message, in a CI log or in an
  issue. See [docs/security.md](docs/security.md).

## Before you open a PR or push

- [ ] Build is warning-free and `ctest` passes locally (Rule 1)
- [ ] New feature has at least 5 unit tests (Rule 2)
- [ ] No real network and no real secret anywhere in the change (Rule 3)
- [ ] `CHANGELOG.md` updated under `## [Unreleased]`
- [ ] Docs changed if the CLI or behavior changed (`docs/contract.md`, `docs/development.md`)
- [ ] Commit message lists any platform or test tier that was **not** run
