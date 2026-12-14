# Koe - Local development

How to build, test and run Koe locally (layout: [architecture.md](architecture.md)).

> **There is no `CMakeLists.txt` yet.** This repo is a documentation baseline; the commands
> below describe the intended workflow and will work once the first code lands (M0). Names of
> CMake options and variables are plans.

Koe is one executable (`koe`) over an internal library (`koe_core`). Unit tests need no network,
no libcurl and no terminal. Real network access is **never** used by any test: the `unit` tier
uses a fake HTTP transport, the `integration` tier a fake server on the loopback interface.

CMake options (planned): `-DKOE_WARNINGS_AS_ERRORS=ON` (CI uses it on Linux),
`-DKOE_BUILD_TESTS=OFF` (tests default to ON only when Koe is the top-level project),
`-DKOE_WITH_CURL=ON|OFF` (the libcurl transport; a documented exception to "optional
dependencies default OFF": **unset** = AUTO, use libcurl when found, and configure still succeeds
without it with a status message, the `koe` executable being built with no transport, exit 5 on every
network command; an **explicit ON means required**: configure fails with a clear error when libcurl
is not found; OFF forces the no-transport build, skips the search and builds `koe_core` and the unit
tests only), `-DKOE_WITH_TUI=ON` (interactive
`koe chat`, M2), `-DKOE_WITH_KIROKU=ON` (optional logging).

## Quick start (this repo only)

Clone only this repo. Foundation dependencies are fetched automatically (see [Dependencies](#dependencies)).

```powershell
git clone https://github.com/Skpow1234/Koe.git
cd Koe
```

Native Windows (gcc / MinGW-w64), unit tests only. No libcurl needed: with `KOE_WITH_CURL` unset and
no libcurl found, configure still succeeds (status message), the `koe` binary has no transport, and the
unit tests run. `-DKOE_WITH_CURL=OFF` makes that explicit and skips the search (an explicit
`-DKOE_WITH_CURL=ON` would fail configure here, since libcurl is required then):

```powershell
cmake -S . -B build-win -G "MinGW Makefiles"
cmake --build build-win
ctest --test-dir build-win -L unit --output-on-failure
```

Native Windows (MSVC, from "Developer PowerShell for VS"):

```powershell
cmake -S . -B build-msvc
cmake --build build-msvc --config Debug
ctest --test-dir build-msvc -C Debug -L unit --output-on-failure
```

Podman (Linux, gcc, libcurl headers installed in the image):

```powershell
podman build -t koe-dev -f Containerfile .
podman run --rm -it -v "${PWD}:/work/Koe" -w /work/Koe koe-dev bash
# inside the container
cmake -S . -B build-linux -G Ninja
cmake --build build-linux
ctest --test-dir build-linux -L unit --output-on-failure
```

Use a separate build folder per environment (`build-win`, `build-linux`, `build-msvc`)
so CMake caches do not clash.

The exact check that is run before every push (a throw-away build directory inside the
container, so no root-owned files land in the repo; fetches the Foundation dependencies by tag):

```powershell
podman build -t koe-dev -f Containerfile .
podman run --rm -v "${PWD}:/work/Koe" -w /work/Koe koe-dev bash -c "cmake -S . -B /tmp/b -G Ninja -DKOE_WARNINGS_AS_ERRORS=ON && cmake --build /tmp/b && ctest --test-dir /tmp/b --output-on-failure"
```

Release and ASan + UBSan variants (planned):

```powershell
podman run --rm -v "${PWD}:/work/Koe" -w /work/Koe koe-dev bash -c "cmake -S . -B /tmp/r -G Ninja -DCMAKE_BUILD_TYPE=Release -DKOE_WARNINGS_AS_ERRORS=ON && cmake --build /tmp/r && ctest --test-dir /tmp/r --output-on-failure"
podman run --rm -v "${PWD}:/work/Koe" -w /work/Koe koe-dev bash -c "cmake -S . -B /tmp/a -G Ninja -DCMAKE_BUILD_TYPE=Debug -DKOE_WARNINGS_AS_ERRORS=ON -DCMAKE_C_FLAGS='-fsanitize=address,undefined -fno-sanitize-recover=all -fno-omit-frame-pointer' -DCMAKE_EXE_LINKER_FLAGS='-fsanitize=address,undefined' && cmake --build /tmp/a && ctest --test-dir /tmp/a --output-on-failure"
```

Trying `koe` by hand against a real endpoint is up to you; keep the key in a file with mode
`0600` (or in `KOE_API_KEY` for a throw-away shell), never on the command line:

```powershell
podman run --rm -it -v "${PWD}:/work/Koe" -w /work/Koe -e KOE_ENDPOINT -e KOE_MODEL -e KOE_API_KEY koe-dev bash -c "cmake -S . -B /tmp/b -G Ninja >/dev/null && cmake --build /tmp/b >/dev/null && echo 'hello' | /tmp/b/koe 'Reply with one word.'; echo exit=`$?"
```

---

## Dependencies

Authoritative list: [relations.md#requires](relations.md#requires). Summary: Irodori (hard),
Shiori (hard from M2), libcurl (system), and the optional Chakai, Ishidatami and Kiroku.

The Foundation repos are resolved by git tag with CMake `FetchContent`, declared in
`cmake/Dependencies.cmake` (planned):

```cmake
# cmake/Dependencies.cmake
include(FetchContent)
set(IRODORI_TAG "main" CACHE STRING "Irodori git tag to fetch (use a vX.Y.Z tag once released)")
FetchContent_Declare(irodori
  GIT_REPOSITORY https://github.com/Skpow1234/Irodori.git
  GIT_TAG        ${IRODORI_TAG})
FetchContent_MakeAvailable(irodori)   # provides Irodori::irodori

# from M2
set(SHIORI_TAG "main" CACHE STRING "Shiori git tag to fetch (use a vX.Y.Z tag once released)")
FetchContent_Declare(shiori
  GIT_REPOSITORY https://github.com/Skpow1234/Shiori.git
  GIT_TAG        ${SHIORI_TAG})
FetchContent_MakeAvailable(shiori)    # provides Shiori::shiori
```

- One CACHE variable per Foundation dependency: `IRODORI_TAG`, `SHIORI_TAG` (and `CHAKAI_TAG`,
  `ISHIDATAMI_TAG`, `KIROKU_TAG` for the optional targets).
- **Bootstrap rule:** until the first tag of a dependency exists, the default pin is `main`
  (temporary); switch to the tag (target: Irodori `v0.3.0`, Shiori `v0.2.0`) as soon as it
  exists. Shiori has no release yet, so the Shiori pin is `main` for now.
- **libcurl is not fetched.** `cmake/Dependencies.cmake` also contains
  `find_package(CURL)` unless `KOE_WITH_CURL` is OFF (unset = AUTO: a missing libcurl is a status
  message, not a configure error; explicit ON = required: a missing libcurl is a configure error with a
  clear message); on Debian-family systems the package is
  `libcurl4-openssl-dev` (already in the `Containerfile`, so the container always builds the
  transport), on Windows a libcurl development package (for example from MSYS2,
  <https://www.msys2.org/>) is needed for an executable with a transport; the unit tests do not
  need one.
- **Order:** FetchContent keeps the first declaration of a name. If an optional target
  (Chakai, Ishidatami) is added, declare Irodori and Shiori before it so Koe's pins win.
- **Headers vs behavior:** `koe_core` takes upstream *headers* from the fetched targets; unit
  tests replace only upstream or system *behavior* (network, tty, rendering) with fakes.
- **Optional dependencies** are separate optional targets, OFF by default, fetched only when
  ON, and never required to build the core:

| Option | Adds target | Fetches / finds |
|--------|-------------|-----------------|
| `KOE_WITH_CURL` (documented exception: unset = AUTO, explicit ON = required, OFF = none) | `koe_http_curl` (the transport of the `koe` executable; without it `koe` has no transport and exits 5 on network commands) | system libcurl (`find_package`), nothing fetched |
| `KOE_WITH_TUI` (default OFF) | `koe_tui` (`koe chat`) | Chakai and Ishidatami (Kuchi transitively) |
| `KOE_WITH_KIROKU` (default OFF) | `koe_kiroku` | Kiroku |

```powershell
cmake -S . -B build-linux -G Ninja -DKOE_WITH_TUI=ON
```

---

## Working on several repos at once

The Foundation folder (`C:\Users\Juan\Desktop\Foundation\`) is only a local convenience.
Nothing in this repo requires it or any sibling checkout.

To work on Koe and an upstream together, override the fetched dependency with a local
checkout using CMake's built-in `FETCHCONTENT_SOURCE_DIR_<DEP>`:

```powershell
# native
cmake -S . -B build-win -G "MinGW Makefiles" `
  -DFETCHCONTENT_SOURCE_DIR_IRODORI=../Irodori `
  -DFETCHCONTENT_SOURCE_DIR_SHIORI=../Shiori
```

Inside Podman, mount the Foundation folder and point at `/work/<Name>`:

```powershell
podman run --rm -it -v "$((Resolve-Path ..).Path):/work" -w /work/Koe koe-dev bash
# inside the container
cmake -S . -B build-linux -G Ninja -DFETCHCONTENT_SOURCE_DIR_IRODORI=/work/Irodori -DFETCHCONTENT_SOURCE_DIR_SHIORI=/work/Shiori
```

For optional targets the same pattern applies (`FETCHCONTENT_SOURCE_DIR_CHAKAI`,
`FETCHCONTENT_SOURCE_DIR_ISHIDATAMI`, `FETCHCONTENT_SOURCE_DIR_KIROKU`).

**Offline:** add `-DFETCHCONTENT_FULLY_DISCONNECTED=ON` together with the overrides.

Keep personal overrides in `CMakeUserPresets.json` (gitignored):

```json
{
  "version": 3,
  "configurePresets": [
    {
      "name": "local-dev",
      "generator": "MinGW Makefiles",
      "binaryDir": "${sourceDir}/build-win",
      "cacheVariables": {
        "FETCHCONTENT_SOURCE_DIR_IRODORI": "../Irodori",
        "FETCHCONTENT_SOURCE_DIR_SHIORI": "../Shiori",
        "FETCHCONTENT_FULLY_DISCONNECTED": "ON",
        "KOE_WITH_CURL": "OFF"
      }
    }
  ]
}
```

(`KOE_WITH_CURL=OFF` here forces the no-transport build for a machine without libcurl; leaving
the option unset also works there, see above, but setting it to ON would fail configure.)

**Release flow:** tag the upstream (e.g. Shiori `v0.2.0`) -> bump `SHIORI_TAG` here -> run the
integration tests (`ctest -L integration`; Linux container).

---

## Standalone mode

Cloning this one repo is enough to configure, build and run `ctest -L unit`, with **no network
peer, no terminal and no libcurl** (with the option unset and no libcurl found, configure still succeeds and builds the
no-transport `koe`; `-DKOE_WITH_CURL=OFF` forces it; an explicit `-DKOE_WITH_CURL=ON` fails configure). Upstream headers (and the real code
for non-faked parts, such as Irodori) are fetched at the pinned tag. Fakes replace upstream or
system **behavior** (network, rendering, terminal loop), never headers. Real network access is
never used in unit tests, and no test contacts a host outside the loopback interface.

| CTest label | What it covers | Needs |
|-------------|----------------|-------|
| `unit` | CLI parsing and exit codes, prompt assembly, config precedence and file parser, secret source order and the `0600` check (on temp files), JSON writer/parser and limits, provider request/response mapping, SSE parser (split at every byte boundary), sanitizer (split escapes and UTF-8), the endpoint URL policy with a **hostile-URL table** (userinfo `http://127.0.0.1@evil`, `localhost.evil.com`, trailing dots, IPv4-mapped IPv6, decimal / octal / hex / short IPv4 forms, IPv6 zone ids, `localhost` resolving to a non-loopback address via a scripted resolver in `fake_http`), exit 5 from a no-transport `koe`, retry/timeouts with `fake_clock`, cancel flag, rendering choice (tty vs pipe) with `shiori_fake`, chat message flow with `chakai_fake`, fuzz-corpus replays; the transport is `fake_http` | No terminal, no network, no libcurl |
| `integration` | The real `koe` binary with the real libcurl transport against the **loopback fake server** (`tests/fake_server/`, plain `http://127.0.0.1:<ephemeral port>`, allowed by the loopback rule, so no test-only switch): success, API errors, connection refused, timeouts, slow drip, oversized bodies, redirects (not followed), mid-stream disconnects; refusal of a non-loopback `http://` endpoint (exit 2, nothing sent to the fake server); a `koe` built with no transport exits 5 (separate configure with `-DKOE_WITH_CURL=OFF`); pty scenarios (Ctrl+C -> 130, rendering at several widths with real Shiori, chat session when `koe_tui` is built); sanitizer/ASan/UBSan builds | libcurl, loopback sockets, a pty; works in a plain Podman container (Linux) |

Fakes (planned, under `tests/fakes/`):

| Fake | Replaces upstream behavior | Minimal subset it must provide | Planned path |
|------|---------------------------|--------------------------------|--------------|
| `fake_http` (transport) | the libcurl transport behind `http.h` | The transport interface only: record the request (URL, headers, body) for assertions; replay a script of status code, headers and body chunks (split at chosen boundaries); inject connect failure, TLS failure, timeout, drop mid-body; script the **resolved / connected address** of a host (loopback or not, changing between calls) to test the loopback rule; honor the cancel check | `tests/fakes/fake_http.c` |
| `fake_clock` | wall-clock and sleeping used by timeouts and backoff | `now()`, `sleep()` advanced by the test, no real waiting | `tests/fakes/fake_clock.c` |
| `shiori_fake` | Shiori rendering (M2) | `shiori_render`-style entry points the answer path calls: returns the input unchanged or with a visible marker per block and wrapped at the requested width; headers come from the fetched Shiori | `tests/fakes/shiori_fake.c` |
| `chakai_fake` (+ Ishidatami input/viewport stubs) | the interactive program loop (M2, only when `KOE_WITH_TUI=ON`) | Scripted key and message events in, captured view out; the functions `koe chat` calls | `tests/fakes/chakai_fake.c` |
| `kiroku_fake` | Kiroku logging (only when `KOE_WITH_KIROKU=ON`) | Captures log records so tests can assert that a secret never appears | `tests/fakes/kiroku_fake.c` |

Irodori is pure (width, styles, colour degrade), so it is used for real in unit tests; no fake is
planned. The loopback fake server is not a fake of an upstream repo but a test peer for the real
transport; it lives in `tests/fake_server/`. TLS failure cases (verification, expired, wrong
host) need a TLS test peer: how to provide one inside the container is an open item; until then
they are covered through `fake_http`'s injected TLS errors only.

Tests never hard-code the Koe version: they compare against `project(VERSION)` (passed in as
`KOE_EXPECT_*`), so a release bump only touches `CMakeLists.txt`, `include/koe/koe.h` and the
changelog.

What can NOT run in a container: native Windows behavior (console, key-file ACL check, libcurl
packaging), real terminal emulators (only a pseudo-terminal), and any test against a real
endpoint (by design: never part of the suite).

---

## Podman

Run from the root of this repo in PowerShell. Mount the parent folder so local
override checkouts are visible at `/work/<Name>` (only needed for the overrides above;
a plain build fetches everything by tag).

```powershell
# one-time: build the image (gcc 15 + CMake + Ninja + libcurl headers)
podman build -t koe-dev -f Containerfile .

# start a shell in the container (repo + siblings mounted)
podman run --rm -it -v "$((Resolve-Path ..).Path):/work" -w /work/Koe koe-dev bash

# inside the container (fetches the Foundation dependencies by tag)
cmake -S . -B build-linux -G Ninja
cmake --build build-linux
ctest --test-dir build-linux -L unit --output-on-failure
```

Interactive use (`koe chat`, M2) and pty-based checks need `-it`; the automated tests create
their own pty. Never pass a real API key with `-e KEY=value` in a shared shell history: use
`-e KOE_API_KEY` (inherit from your environment) or mount a `0600` key file.

If the mount is empty, run `podman machine start` first and make sure the repo
is under a folder shared with the Podman machine (`C:\Users\...` by default).

---

## Native Windows (gcc / MSVC)

Install a gcc toolchain (WinLibs build of MinGW-w64):

- Download: <https://winlibs.com/> (pick a UCRT, POSIX threads build)
- Or with winget: `winget install BrechtSanders.WinLibs.POSIX.UCRT`
- Alternative: MSYS2, <https://www.msys2.org/> (also the easiest source of a libcurl development package)

Open a new terminal so `gcc` is on `PATH`, then:

```powershell
gcc --version
cmake -S . -B build-win -G "MinGW Makefiles" -DKOE_WITH_CURL=OFF
cmake --build build-win
ctest --test-dir build-win -L unit --output-on-failure
```

MSVC is also planned (see [tech-stack.md](tech-stack.md)); use the
"Developer PowerShell for VS" and `cmake -S . -B build-msvc`. The Windows build of the real
transport, the key-file permission check and the interactive mode are unverified plans.
