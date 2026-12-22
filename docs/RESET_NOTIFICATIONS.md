# Quota alerts

Settings > Sources and alerts holds one card, "Quota alerts", for every service:

- **Service quota resets**, on by default. Every 5-hour and weekly quota that was
  used and fills up again, early resets included.
- **Quota is low**, **Will run out before it resets** and **Balance is low**, off by default.

The table above the card chooses which sources may alert at all.

macOS is asked for permission when an alert is switched on, or when the first
event of a new installation happens. Without permission the page leads to System Settings.

Only fresh figures that were read successfully are compared (`QuotaAlertDetector`).
Resets are told once a cycle, separately for every account and quota. First
readings, accounts that were removed and readings that repeat do not alert. What was already told
is kept over a restart. QuotaClock has to be running; nothing is asked for more often because of alerts,
and there is no push server.

Until build 176 there were two switches, one for Codex and one for all other
services. Both are gone, and their stored values are no longer read.

## Release record of 1.1.0, when only Codex was covered

Validation: 169 Core tests passed, including reset/deduplication/persistence,
stale data, delayed rollover and account changes. Release build succeeded.
Installed General and onboarding controls were checked through accessibility;
brand wordmarks were visually checked. Actual quota-reset banner delivery is not
yet verified against a live reset.

Release evidence (2026-10-07): application notarization Accepted, submission
`0fa9d98f-880f-4d35-bf17-41ed6fb84e6e`. Application and standalone saver stapled;
installed 1.1.0 (81) passed codesign, stapler validation and Gatekeeper assessment
with `source=Notarized Developer ID`. Original app backed up under
`build.noindex/install-backups/pre-1.1.0/`. Current system notification permission
was denied; the app correctly exposes the System Settings link.

DMG notarization also Accepted: `9c635c4d-21ec-4f45-b783-f224f84332a3`.
Installer: `QuotaClock-1.1.0-81.dmg`. Release assets include the notarized installer, signed Sparkle ZIP, appcast and
SHA-256 checksums.
