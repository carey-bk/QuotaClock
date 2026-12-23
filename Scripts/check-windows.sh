#!/bin/zsh
# Usage: check-windows.sh [--dark] [--language english] [--activate] [--guide] [--empty | --trouble] [--height points] [--only prefix] [--settings] [--saver] [--output folder] [--stay]
# Opens the app's real main window and settings on a copy of this Mac's figures, checks how they open and takes a picture of each page.
# BUILD_ONLY=1 compiles without opening anything.
# --demo shows made-up accounts and figures only, for pictures that are published.
# --settings shows the settings dialog of every source.
# --sidebar ROUNDS [--page overview|source|settings] hides and shows the sidebar and tells how long the main thread was held up, instead of taking pictures.
# --swipes ROUNDS checks how the chart of the overview answers to swipes and how smoothly it follows.
# --pinches ROUNDS --home X,Y does the same with two fingers that move apart and together; X,Y is where the button of the chart is.
# --quit quits while a dialog is open. --reopen checks that the window comes back as large as it was left.
# --saver also opens the full-screen saver preview, which covers the screen for two seconds.
# It stays in the background; --activate also brings it forward, which takes the keyboard for a few seconds.
set -euo pipefail
cd "${0:A:h:h}"
work="${WORK:-$PWD/build.noindex/redesign}"
BUILD_ONLY=1 zsh Scripts/render-redesign.sh
bundle="$work/Windows.app/Contents"
mkdir -p "$bundle/MacOS" "$bundle/Resources"
if [[ ! -e "$bundle/Resources/Assets.car" || -n "$(find Assets/QuotaClock.xcassets -newer "$bundle/Resources/Assets.car" -print -quit)" ]]; then
  xcrun actool Assets/QuotaClock.xcassets --compile "$bundle/Resources" --platform macosx --minimum-deployment-target 14.0 \
    --accent-color AccentColor --output-partial-info-plist "$work/accent.plist" > /dev/null
fi
cat > "$bundle/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><dict><key>CFBundleIdentifier</key><string>com.quotaclock.check-windows</string><key>CFBundleName</key><string>QuotaClock Check</string><key>CFBundleExecutable</key><string>Windows</string><key>CFBundlePackageType</key><string>APPL</string><key>NSPrincipalClass</key><string>NSApplication</string><key>NSAccentColorName</key><string>AccentColor</string></dict></plist>
PLIST
if [[ ! -e "$bundle/MacOS/Windows" || -n "$(find Sources/QuotaClockApp Sources/Shared Scripts/check-windows.swift Scripts/demo-figures.swift "$work/module/libQuotaCore.dylib" -newer "$bundle/MacOS/Windows" -print -quit)" ]]; then
  xcrun swiftc -suppress-warnings -D ONBOARDING_PREVIEW -parse-as-library -I "$work/module" -L "$work/module" -lQuotaCore -Xlinker -rpath -Xlinker "$work/module" \
    Sources/QuotaClockApp/*.swift Sources/Shared/*.swift Scripts/check-windows.swift Scripts/demo-figures.swift -o "$bundle/MacOS/Windows"
fi
[[ -n "${BUILD_ONLY:-}" ]] || "$bundle/MacOS/Windows" "$@"
