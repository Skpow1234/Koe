# Changelog

All notable changes to this project are documented here, in the style of
[Keep a Changelog](https://keepachangelog.com/). Versions follow the policy in
[docs/contract.md](docs/contract.md#versioning).

## [Unreleased]

- Initial documentation baseline.
- Docs only, no code: decided how `KOE_WITH_CURL` behaves (documented exception to "optional dependencies
  default OFF"): an explicit `-DKOE_WITH_CURL=ON` means libcurl is required, so configure **fails** with a
  clear error when libcurl is not found; only the unset default falls back (AUTO): without libcurl, configure
  succeeds and `koe` has no transport, exit 5 (`koe: built without an HTTP transport`);
  `-DKOE_WITH_CURL=OFF` forces no transport. Added exit code 5.
- Docs only, no code: decided the exit-5 check order: after the command line is parsed (so usage errors, exit 2,
  come first) and before the config file and the key are read.
- Docs only, no code: decided the loopback `http://` rule (127.0.0.0/8, `::1`, `localhost`, and the
  resolved / connected address must be loopback; any other plain `http://` is refused with exit 2;
  https always verified, no redirects), with a hostile-URL test list.
