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
- **So does a SwiftUI `Canvas`.** As soon as one is on screen, its renderer keeps a pool of 27 textures of 8 MB each
  (217 MB) for a few seconds, again after every update that redraws it. With the cycle chart and the activity grid as
  Canvases, build 145 reached 330 MB within 3 s of every start, window or not. Both are now worked out as paths
  (`Sketch`) and shown as ordinary shapes, and they are drawn again only when what they show changes. Clips are cut
  into the paths with `Path.intersection`, so no mask or offscreen layer is needed either.
- **A closed menu panel shows nothing.** Its "updated … ago" kept counting every second for good once the panel had
  been opened (`MenuPanelPresence`).

## Sleep, quitting and logins (build 143)

A closed Mac wakes by itself for 2 to 23 seconds, 26 times on 2026-12-20. Until build 142 the app began its reads in
these moments. They cost battery, mostly failed, and the next sleep cut them off. That is dangerous for Codex: a
renewal ends the old login at once, so a Codex that is stopped before it has stored the new one signs the account out.

- **Nothing is read from the moment the Mac goes to sleep until someone wakes it** (`SnapshotController.asleep`,
  `SleepObserver`). `NSWorkspace.didWakeNotification` is not sent for the short wakes. The panel and the window end
  the pause as well.
- **A read that may renew a login is never just stopped.** When it is called off or out of time, it may still finish
  the request in which Codex renews (`IsolatedCodexRPC.renewalGrace`). Sleeping and quitting call the reads off and
  wait for that (`CodexAccountStore.settle`), usually one to two seconds.
- **Remains of an interrupted read never block an account.** Without a usable login in them the Keychain's copy counts,
  and signing in again replaces whatever is left.
- **One source cannot hold up the others.** After three minutes it counts as timed out, and it is not started a second
  time until the first attempt is over.
- **Claude's login is renewed only by Claude.** While its access has run out, the last figures stay, and the source is
  read again as soon as the stored login changes.

Build 143 uses 72 MB (96 MB at most after the start) and 0.4% CPU without a window while one account is in use and
read every minute. The first minutes after a start show more because of the first reading of the logs.

Build 151 with the overview open, measured alone on 2026-12-21: 82 MB, 99 MB at most after the start, 0.41% CPU over
127 s with four Codex accounts in use. Build 145 had reached 334 MB at the start and 1.05% CPU.

## Widgets (1.4.0, build 186)

Measured on 2026-12-23 with eight sources, an overview widget on the desktop and Claude in use all the time.

| | Build 184 | Build 186 |
|---|---|---|
| CPU of the widget | 2.1% | 0.4% |
| CPU time of one widget reload | about 6 s | about 0.9 s |
| CPU of the app, overview open | 1.1 to 1.7% | 0.4% |
| CPU of the app, no window | not measured | 0.6% (build 185) |
| Memory of the app, overview open | 113 to 134 MB | 89 MB |

Build 184 was recorded for 240 to 305 s, builds 185 and 186 for 180 to 240 s. `leaks` found none in build 184.

- **A widget is not a child of the app**, so measuring the app and its helpers misses it. Look at `QuotaWidget` as well.
- **A widget reload draws every picture of the coming two hours at once**, in each appearance the system may need. There
  were 41 of them, and the app asked for a reload with nearly every reading. Now there are 18, and figures that merely
  move wait three minutes since the last reload. A source that comes or goes, or a quota that turns orange or red, does
  not wait. See `WidgetPace`.
- **`accessibilityElement(children: .combine)` took half the time of a picture**, because every text is resolved once more
  with all its fonts. Lines of a widget have one spoken sentence instead (`SourceList.spoken`).
- **Reading the logs leaves emptied buffers behind.** They are given back afterwards (`giveBackMemory`).
