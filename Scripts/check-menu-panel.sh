#!/bin/zsh
# Usage: check-menu-panel.sh [--english] [--dark] [--many | --key] [--output folder]
# Compiles the app's panel against fixtures and drives it. WORK overrides the build folder.
set -euo pipefail
cd "${0:A:h:h}"
work="${WORK:-$PWD/build.noindex/redesign}"
BUILD_ONLY=1 zsh Scripts/render-redesign.sh
bundle="$work/Check.app/Contents"
mkdir -p "$bundle/MacOS" "$bundle/Resources"
cp "$work/Render.app/Contents/Resources/Assets.car" "$bundle/Resources/Assets.car"
cat > "$bundle/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><dict><key>CFBundleIdentifier</key><string>com.quotaclock.check-menu-panel</string><key>CFBundleExecutable</key><string>Check</string><key>CFBundlePackageType</key><string>APPL</string><key>LSUIElement</key><true/></dict></plist>
PLIST
if [[ ! -e "$bundle/MacOS/Check" || -n "$(find Sources/QuotaClockApp Sources/Shared Scripts/check-menu-panel.swift "$work/module/libQuotaCore.dylib" -newer "$bundle/MacOS/Check" -print -quit)" ]]; then
  xcrun swiftc -suppress-warnings -D ONBOARDING_PREVIEW -parse-as-library -I "$work/module" -L "$work/module" -lQuotaCore -Xlinker -rpath -Xlinker "$work/module" \
    Sources/QuotaClockApp/*.swift Sources/Shared/*.swift Scripts/check-menu-panel.swift -o "$bundle/MacOS/Check"
fi
"$bundle/MacOS/Check" "$@"
