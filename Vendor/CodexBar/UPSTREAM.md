# CodexBar data engine

Source: https://github.com/steipete/CodexBar
Pinned commit: 1a9a8cba8b445d351b10a263bbe7317e8b0cd486
License: MIT (see LICENSE; bundled source components retain their own license files).

QuotaClock vendors the core, bundled provider plugins, and CLI. Package.swift is reduced to these targets to avoid upstream app/UI dependencies. No runtime download or clone is required. Build with Scripts/build-provider-engine.sh. Core and CLI sources are otherwise kept upstream-compatible; any local patches must be documented here.

## Update log

- 2026-12-18: moved from `6e118bdb` (2026-10-10) to `1a9a8cba` (2026-12-14) for Antigravity 2.x support: the current Hub app no longer passes `--csrf_token` on the language server command line, and the newer engine reads quota through its supported path. Package.swift remains reduced to CQuickJS, CSQLite3 (Linux-only system library), CodexBarCore and CodexBarCLI; dependency floors follow upstream. No local source patches.

## Local patches

- 2026-12-19, `AntigravityProviderDescriptor.swift`: `agy usage` runs with `--log-file agy.log`, relative to its temporary directory. Without it every quota read leaves another log file in `~/.gemini/antigravity-cli/log`. Keep this when updating the engine, unless upstream does the same.
