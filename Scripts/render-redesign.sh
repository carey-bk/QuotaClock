#!/bin/zsh
# Usage: render-redesign.sh cards|menu|widgets|saver [--live] [--dark] [--language chinese] [--backdrop wallpaper|white|black]
#        [--name file] [--output folder]
# BUILD_ONLY=1 compiles without rendering. WORK overrides the build folder.
set -euo pipefail
cd "${0:A:h:h}"
work="${WORK:-$PWD/build.noindex/redesign}"
bundle="$work/Render.app/Contents"
mkdir -p "$work/module" "$bundle/MacOS" "$bundle/Resources"
cp /Applications/QuotaClock.app/Contents/Resources/Assets.car "$bundle/Resources/Assets.car"
cat > "$bundle/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><dict><key>CFBundleIdentifier</key><string>com.quotaclock.render-redesign</string><key>CFBundleExecutable</key><string>Render</string><key>CFBundlePackageType</key><string>APPL</string><key>LSUIElement</key><true/></dict></plist>
PLIST
newer() { [[ ! -e "$1" ]] || [[ -n "$(find "${@:2}" -newer "$1" -print -quit)" ]]; }
if newer "$work/module/libQuotaCore.dylib" Sources/QuotaCore; then
  xcrun swiftc -suppress-warnings -parse-as-library -emit-library -emit-module -enable-testing -module-name QuotaCore Sources/QuotaCore/*.swift \
    -emit-module-path "$work/module/QuotaCore.swiftmodule" -o "$work/module/libQuotaCore.dylib" \
    -Xlinker -install_name -Xlinker @rpath/libQuotaCore.dylib
fi
if newer "$bundle/MacOS/Render" "$work/module/libQuotaCore.dylib" Sources/Shared Scripts/render-redesign.swift; then
  xcrun swiftc -suppress-warnings -parse-as-library -I "$work/module" -L "$work/module" -lQuotaCore -Xlinker -rpath -Xlinker "$work/module" \
    Sources/Shared/*.swift Scripts/render-redesign.swift -o "$bundle/MacOS/Render"
fi
[[ -n "${BUILD_ONLY:-}" ]] || "$bundle/MacOS/Render" "$@"
