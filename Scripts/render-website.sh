#!/bin/zsh
# Usage: render-website.sh [windows|surfaces]
# Exports the figures behind the interactive interfaces of the website, and draws the pictures that stand in for them without JavaScript, in English and both kinds of Chinese.
# All accounts and figures are made up (demo-figures.swift). Look at every picture before publishing it.
# Windows of this script stand behind all others for a few seconds. WORK overrides the build folder. Needs Pillow for WebP.
set -euo pipefail
cd "${0:A:h:h}"
export WORK="${WORK:-$PWD/build.noindex/redesign}"; work="$WORK" raw="$WORK/website"
languages=(en:english zh-hans:chinese zh-hant:traditionalChinese)
mkdir -p "$raw"
# Builds the module, the resources and the window checker once, before anything runs side by side.
BUILD_ONLY=1 zsh Scripts/check-windows.sh
if [[ "${1:-surfaces}" == surfaces ]]; then
  bundle="$work/Website.app/Contents"
  mkdir -p "$bundle/MacOS" "$bundle/Resources"
  cp "$work/Windows.app/Contents/Resources/Assets.car" "$bundle/Resources/Assets.car"
  sed -e 's/check-windows/render-website/' -e 's/>Windows</>Website</' "$work/Windows.app/Contents/Info.plist" > "$bundle/Info.plist"
  if [[ ! -e "$bundle/MacOS/Website" || -n "$(find Sources/QuotaClockApp Sources/Shared Scripts/render-website.swift Scripts/demo-figures.swift "$work/module/libQuotaCore.dylib" -newer "$bundle/MacOS/Website" -print -quit)" ]]; then
    xcrun swiftc -suppress-warnings -D ONBOARDING_PREVIEW -parse-as-library -I "$work/module" -L "$work/module" -lQuotaCore -Xlinker -rpath -Xlinker "$work/module" \
      Sources/QuotaClockApp/*.swift Sources/Shared/*.swift Scripts/render-website.swift Scripts/demo-figures.swift -o "$bundle/MacOS/Website"
  fi
  "$bundle/MacOS/Website" "$raw"
fi
if [[ "${1:-windows}" == windows ]]; then
  jobs=()
  for entry in $languages; do
    folder="${entry%%:*}" language="${entry##*:}"
    "$work/Windows.app/Contents/MacOS/Windows" --demo --language "$language" --width 1000 --height 850 --output "$raw/$folder/light" --only 1- > "$raw/$folder-overview.log" & jobs+=($!)
  done
  for job in $jobs; do wait "$job"; done
fi
python3 Scripts/pack-website-images.py "$raw"
