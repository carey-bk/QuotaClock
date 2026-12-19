#!/bin/zsh
# Developer ID signed trial install over /Applications and the existing saver bundle.
# Bumps the build number, keeps a backup, does not notarize or upload anything.
set -euo pipefail
cd "${0:A:h:h}"
products=build.noindex/Build/Products/Release
app=/Applications/QuotaClock.app
saver="/Library/Screen Savers/QuotaClock.saver"
lsregister=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
saver_dir="$(dirname "$saver")"
if [[ ! -w "$saver_dir" && ! -w "$saver" ]]; then
  echo "Cannot write to $saver_dir; run with sufficient permissions to install the screen saver."
  exit 1
fi
old=$(sed -n 's/.*CURRENT_PROJECT_VERSION: \([0-9]*\).*/\1/p' project.yml | head -1); new=$((old + 1))
bumped=0
rollback_version() {
  if [[ "$bumped" -eq 1 ]]; then
    sed -i '' "s/CURRENT_PROJECT_VERSION: $new/CURRENT_PROJECT_VERSION: $old/" project.yml
    sed -i '' "s/CURRENT_PROJECT_VERSION = $new;/CURRENT_PROJECT_VERSION = $old;/g" QuotaClock.xcodeproj/project.pbxproj
  fi
}
trap rollback_version ERR
sed -i '' "s/CURRENT_PROJECT_VERSION: $old/CURRENT_PROJECT_VERSION: $new/" project.yml
sed -i '' "s/CURRENT_PROJECT_VERSION = $old;/CURRENT_PROJECT_VERSION = $new;/g" QuotaClock.xcodeproj/project.pbxproj
bumped=1
mkdir -p build.noindex
log=build.noindex/install-release.log
if ! /usr/bin/xcodebuild -project QuotaClock.xcodeproj -scheme QuotaClock -configuration Release -derivedDataPath build.noindex build > "$log" 2>&1; then
  grep -E "error:" "$log" | sort -u | head -20; echo "Build failed; restored build number $old and nothing was installed. See $log"; exit 1
fi
[[ $(/usr/libexec/PlistBuddy -c 'Print CFBundleVersion' "$products/QuotaClock.app/Contents/Info.plist") == "$new" ]] || { echo "Built version is not $new"; exit 1; }
if ! sign_out=$(python3 Scripts/sign-release.py 2>&1); then
  echo "$sign_out"; echo "Signing failed; restored build number $old and nothing was installed."; exit 1
fi
echo "$sign_out" | tail -1
bumped=0
trap - ERR
backup_root="build.noindex/install-backups"
backup="$backup_root/$(date +%Y%m%d-%H%M%S)"; mkdir -p "$backup"
[[ -d "$app" ]] && ditto "$app" "$backup/QuotaClock.app"
[[ -d "$saver" ]] && ditto "$saver" "$backup/QuotaClock.saver"
# Retain only the 3 most recent timestamped backups; unregister older app bundles first.
old_backups=("$backup_root"/*(N/On))
if (( ${#old_backups[@]} > 3 )); then
  for stale in "${old_backups[@]:3}"; do
    [[ -d "$stale/QuotaClock.app" ]] && "$lsregister" -u "$PWD/$stale/QuotaClock.app" 2>/dev/null || true
    rm -rf "$stale"
  done
fi
osascript -e 'tell application id "com.quotaclock.app" to quit' 2>/dev/null || true
for _ in {1..40}; do pgrep -x QuotaClock >/dev/null || break; sleep 0.25; done
pgrep -x QuotaClock >/dev/null && { echo "QuotaClock is still running; nothing was replaced"; exit 1; }
rm -rf "$app"; ditto "$products/QuotaClock.app" "$app"
mkdir -p "$saver"
rsync -a --delete "$products/QuotaClock.saver/" "$saver/"
/usr/bin/pluginkit -r "$PWD/$products/QuotaClock.app/Contents/PlugIns/QuotaWidget.appex" 2>/dev/null || true
"$lsregister" -u "$PWD/$products/QuotaClock.app" 2>/dev/null || true
"$lsregister" -f "$app"
/usr/bin/pluginkit -a "$app/Contents/PlugIns/QuotaWidget.appex"
codesign --verify --deep --strict "$app" && codesign --verify --deep --strict "$saver"
open "$app"
for _ in {1..40}; do pgrep -x QuotaClock >/dev/null && break; sleep 0.25; done
pgrep -x QuotaClock >/dev/null || { echo "Installed build $new but it did not launch"; exit 1; }
echo "Installed and launched build $new ($(codesign -dv "$app" 2>&1 | grep TeamIdentifier)); backup in $backup"
