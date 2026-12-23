# QuotaClock update releases

QuotaClock 1.0 embeds Sparkle 2.10.0. `Scripts/prepare-sparkle.sh` downloads the
official binary distribution once and checks its pinned SHA-256 before extraction.
No Sparkle source repository clone or dependency download runs inside the app.

The app checks `https://github.com/carey-bk/QuotaClock/releases/latest/download/appcast.xml`
once per day by default. Users can disable automatic checks or request a check
from About or the app menu. Available updates appear on About and add a red dot to the menu panel’s Settings button. An explicit opt-out is preserved; background checks stay silent. Downloads require confirmation. Profile submission
and automatic downloads are disabled. Archives are Ed25519-verified before extraction.

## Small updates

`Scripts/package-update.py` compares the new version with the archives of the
latest three releases under `build.noindex/release-VERSION/` and writes one
`.delta` file for each, signed with the same key and listed under
`sparkle:deltas` in `appcast.xml`. Sparkle downloads the one made for the build
it finds installed. When there is none, or the installed app was changed, it
downloads the whole archive instead, without asking again. A file that would save
less than a third is left out. From 1.3.1 to 1.3.2 the small update is 0.7 MB
instead of 60 MB.

Each file is applied to the earlier version as a trial before it is listed.
`python3 Scripts/check-delta-update.py` lets real Sparkle update two throwaway
apps from a feed on this Mac, once with a small update and once with the fallback.

Apps from 1.0 on understand these files, so the first release published with
them already updates 1.3.x this way.

## Signing key

The release signing key is stored only in the macOS login Keychain under Sparkle's
account `com.quotaclock.app`. Create/retrieve its public key using:

```sh
build.noindex/sparkle-tools/bin/generate_keys --account com.quotaclock.app
```

Only the public key belongs in `project.yml` / `Config/App-Info.plist`. Keep the
private key secure and backed up outside the repository. Never rotate it casually:
existing installations trust this key. Developer ID code signing is separate from
Sparkle archive signing and from Apple notarization.

## Release procedure

1. Increment both the marketing version and numeric build in `project.yml`.
2. Run `bash Scripts/prepare-sparkle.sh`, `xcodegen generate`, and `swift test`.
3. Build Release with Xcode using the release Developer ID, then run
   `python3 Scripts/sign-release.py`. This signs Sparkle helpers and all nested
   components inside-out with hardened runtime and secure timestamps, preserving
   entitlements. A normal Xcode build alone is insufficient for distribution.
4. Archive the app with `ditto -c -k --keepParent`, submit with `xcrun notarytool`
   using a Keychain profile, and require Accepted. Staple and validate the app
   and standalone saver. Verify `spctl --assess --type execute` accepts the app.
   Never put credentials in scripts or source control.
5. Package the DMG using `Scripts/package-dmg.py`, and the updater archive with
   `python3 Scripts/package-update.py --output build.noindex/release-VERSION`.
   The archives of earlier releases must be in their `release-VERSION` folders;
   download them from GitHub if they are missing.
   Sign the final DMG with Developer ID and a secure timestamp, submit it for
   notarization, and staple/validate after Accepted. Generate checksums last.
6. Publish a GitHub Release containing the DMG, app-only ZIP, every `.delta` file,
   `appcast.xml`, and checksums. Every new latest release MUST include `appcast.xml` and its referenced
   ZIP; omitting them breaks the stable update URL. Never mark a prerelease latest.
7. Check the public latest appcast URL, verify the archive signature and checksum,
   and exercise Check for Updates in the installed app.

The update ZIP includes the widget and an embedded `QuotaClock.saver`. Sparkle
updates the application bundle only. The install button under Widgets and Screen Saver opens
the embedded saver with macOS's installer so the user's chosen system/user
installation location and authorization are respected. No automatic privileged
screen saver replacement runs during app update.

0.x users must manually install 1.0 once; they do not have an updater to bootstrap.

## v1.3.2: external Codex account switches

Previously handed-off Codex accounts can continue quota reads using their saved access tokens after another application switches the active account. While active, updated credentials are saved in Keychain without taking ownership of the external application's refresh-token lifecycle. Same-account access-token changes trigger recovery, and authentication failures retry every 15 minutes.

This does not guarantee indefinite authentication: an expired saved access token needs updated credentials or a separate sign-in. QuotaClock does not overwrite the active Codex login during monitoring or rotate externally owned refresh tokens.
