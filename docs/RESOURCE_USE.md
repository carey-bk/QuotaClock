# Resource use — 1.3.2 (136)

Measured on 2026-12-19 on one Mac with four Codex accounts, Claude, Antigravity and DeepSeek, "Automatic" refresh
and the main window open on the overview. "Helpers" are the processes the app starts: Codex, the provider engine and
everything these start themselves.

| | Build 133 | Build 136 |
|---|---|---|
| Memory of the app | 696 MB | 85 MB |
| Highest memory after the start | 5.7 GB | 102 MB |
| CPU of the app | 0.77% | 0.24% |
| CPU of the helpers | 2.65% | 0.79% |
| Wakeups | 6.9 per second | 0.5 per second |
| Processes started | 567 per hour | 138 per hour |
| Disk writes, app and helpers | 782 MB per hour | 216 MB per hour |
| Downloads, app and helpers | 38 MB per hour | 3 MB per hour |

Build 133 was recorded for 305 s, build 136 for 600 s after its first five minutes. The figures depend on how much the
accounts are in use.

## What to keep

- **Claude's logs are read in pieces of 1 MB.** They add up to gigabytes. Reading whole files took 5.6 GB at every
  start, and more than 500 MB of it stayed with the app. The first reading still takes about 5 s of CPU time.
- **"Automatic" follows the figures.** A source is read every minute while its figures move. Then the wait grows to a
  fifth of the time they have stood still, up to 5 minutes (10 for Claude and Antigravity), but never past a reset.
  While the displays sleep it is 14 minutes. Opening the panel or the window reads whatever is older than the
  shortest interval. The other choices keep their pace. See `RefreshPreference.nextRefresh`.
- **A Codex quota read starts without plugins, skills and models.** Each one runs in an empty home, so whatever Codex
  fetches or unpacks at its start would come again every time. The app-server does not look at `models_cache.json`;
  only a list of its own (`model_catalog_json`) keeps it from downloading 600 KB of models. One model is enough. When
  an updated Codex refuses the list, the read is repeated without it and a new one is kept. See `CodexModelList`.
- **Antigravity is the most expensive source.** Each read starts `agy` with all its plugins and the user's MCP servers:
  about 1 s of CPU time, 190 MB of memory and 8 MB of disk writes. Nothing was found to prevent that, so it happens at
  most every 5 minutes. The engine is told where `agy` is, because it would otherwise ask two login shells.
- **Swift Charts takes over 200 MB of graphics memory for a moment whenever a chart is drawn.** What is always on
  show, like the overview, is drawn with plain shapes. The trend on the source pages still uses it.
