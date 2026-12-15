#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export COPYFILE_DISABLE=1
bash scripts/setup_sparkle.sh
sparkle="$(python3 scripts/sparkle_config.py directory)"
qa="$(mktemp -d /private/tmp/NetMeterMenuTest.XXXXXX)"
trap 'rm -rf "$qa"' EXIT
contents="$qa/MenuTest.app/Contents"
mkdir -p "$contents/MacOS" "$contents/Resources" .build/qa/menu/module-cache
for language in Resources/Localization/*.lproj; do
  python3 scripts/copy_bundle.py "$language" "$contents/Resources/$(basename "$language")"
done
cat >"$contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
  <key>CFBundleExecutable</key><string>MenuTest</string>
  <key>CFBundleIdentifier</key><string>netmeter.qa.menu.$(uuidgen)</string>
  <key>LSUIElement</key><true/>
</dict></plist>
PLIST
sources=()
while IFS= read -r source; do sources+=("$source"); done < <(
  find Sources/NetMeter -name '*.swift' ! -name '._*' ! -name 'NetMeterApp.swift' | sort
)
swiftc -sdk "$(xcrun --sdk macosx --show-sdk-path)" -module-cache-path .build/qa/menu/module-cache \
  -F "$sparkle" -framework Sparkle -Xlinker -rpath -Xlinker "$sparkle" \
  "${sources[@]}" Tests/InterfaceMenuTests.swift -o "$contents/MacOS/MenuTest"
"$contents/MacOS/MenuTest"
