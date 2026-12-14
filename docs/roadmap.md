# Koe - Roadmap

Backlog of ideas beyond M3 ([milestones.md](milestones.md)). **Not a commitment:** nothing here
is scheduled, versioned or promised, and every item must still pass the rules in
[security.md](security.md). Open questions are marked as such.

| Idea | Notes | Status |
|------|-------|--------|
| Multiple provider profiles | Named profiles in the config file (`--profile NAME`): endpoint, model, key file, limits per profile; builds on the provider vtable | idea |
| Tool / function calling | Letting the model request actions. Conflicts with "model output is never executed"; would need an allow-list, explicit confirmation per call and a sandbox story | **open question**, may be rejected |
| Attachments / file context | `--file PATH` adds file text to the prompt with strict size limits, UTF-8 checks and a clear "this leaves your machine" note; no globbing of secrets-looking files | idea |
| Token counting and cost display | Show usage reported by the endpoint on stderr (never stdout); optional budget guard. Counting locally needs a tokenizer: not planned | idea |
| Response caching | Cache keyed by a hash of the request, opt-in, stored `0600`, never keyed or stored with the API key | idea |
| Conversation branching | Fork a history at a message, switch between branches in `koe chat` | idea (needs the M2 history format) |
| Shell-command suggestion mode | `koe` proposes a command; the user sees it and must confirm explicitly (a confirm step in the style of the Kogatana `confirm` command); Koe **never auto-executes**, only prints the command or hands it to the user's line editor | idea, security review first |
| Local-model endpoint presets | Presets for local servers (loopback endpoint, no key, relaxed model-name rules); builds on the decided loopback-HTTP rule in [contract.md](contract.md#decisions) (loopback only; any other plain `http://` stays refused) | idea |
| Retries with backoff and rate-limit headers | M3 has basic retries; later: honor `Retry-After`-style hints, jitter, a per-run time budget | idea |
| Config wizard form | First-run setup as a form (the Toi program), writing the config file and key-file path with correct permissions; never storing the key in the config | idea (optional target, would add Toi to the Requires table) |
| Shell completions | Generated completion scripts for PowerShell and POSIX-style shells | idea |
| Man page | `koe.1` generated from the CLI definition; kept in sync by a test | idea |

## Not planned

- Telemetry or usage reporting of any kind.
- Automatic execution of anything produced by the model.
- Own TLS or own HTTP/2 stack.
