# CodexBar data engine

Source: https://github.com/steipete/CodexBar
Pinned commit: 1a9a8cba8b445d351b10a263bbe7317e8b0cd486
License: MIT (see LICENSE; bundled source components retain their own license files).

QuotaClock vendors the core, bundled provider plugins, and CLI. Package.swift is reduced to these targets to avoid upstream app/UI dependencies. No runtime download or clone is required. Build with Scripts/build-provider-engine.sh. Core and CLI sources are otherwise kept upstream-compatible; any local patches must be documented here.

## Update log

- 2026-12-18: moved from `6e118bdb` (2026-10-10) to `1a9a8cba` (2026-12-14) for Antigravity 2.x support: the current Hub app no longer passes `--csrf_token` on the language server command line, and the newer engine reads quota through its supported path. Package.swift remains reduced to CQuickJS, CSQLite3 (Linux-only system library), CodexBarCore and CodexBarCLI; dependency floors follow upstream. No local source patches.

## Local patches

- 2026-12-19, `AntigravityProviderDescriptor.swift`: `agy usage` runs with `--log-file agy.log`, relative to its temporary directory. Without it every quota read leaves another log file in `~/.gemini/antigravity-cli/log`. Keep this when updating the engine, unless upstream does the same.
- 2026-12-19, `AntigravityLocalReader.swift`: recursively strip routing/effort/trial suffixes (`-tiered`, `-thinking`, `-trial`, `-xhigh`, `-high`, `-medium`, `-low`, `-minimal`, `-h`) in `pricingBaseModelID(for:)` so catalogued base models resolve pricing instead of staying unpriced, and track `unpricedTokens` on model breakdowns and hourly buckets.
- 2026-12-19, `CostUsageModels.swift`, `CostUsageTemporalTotals.swift`, `CostUsageScanner*.swift`, `CostUsageCacheModels.swift`, `CostUsageFetcher.swift`, `CLICostCommand.swift`: retain `rate_limits.secondary.resets_at` and `rate_limits.plan_type` on Codex usage rows (`currentCodexParserRevision = 17`) to aggregate recent local `codexWindows`, track `unpricedTokens` on model breakdowns and hourly entries, and emit recent 14-day `hourly` and `codexWindows` arrays in `cost --format json`.
- 2026-12-20, `CLIPayloads.swift`: `resetCredits` in the usage JSON has an `expirations` list with the expiry of every unused reset, soonest first and null for one that has none, and is filled for Codex, Claude and Grok instead of Codex alone. Upstream keeps these dates typed but does not write them out. `available` and `nextExpiresAt` are as before.
- 2026-12-21, `CLIUsageCommand.swift`, `AntigravityProviderDescriptor.swift`, `AntigravityLogIdentity.swift`: `run` takes an `inspect` closure that sees the temporary directory before it is removed. The Antigravity reader takes the signed-in Google account from the `applyAuthResult: email=` line of `agy.log` and reports it as `identity.accountEmail`, which `agy usage` itself does not. QuotaClock keeps the readings of each account apart with it.
