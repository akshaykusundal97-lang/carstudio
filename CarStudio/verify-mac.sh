#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
xcodebuild -version
project=(-project CarStudio.xcodeproj -scheme CarStudio)
xcodebuild "${project[@]}" -list
device="${DEVICE_ID:-$(xcrun simctl list devices available -j | python3 -c 'import json,sys
rows = [d for r,li in json.load(sys.stdin)["devices"].items() if "iOS" in r for d in li if d["name"].startswith("iPhone")]
rows.sort(key=lambda d:d["state"]!="Booted")
print(rows[0]["udid"] if rows else "")')}"
if [[ -z "$device" ]]; then
  echo "Install an iOS 17 or newer iPhone simulator in Xcode, then retry." >&2
  exit 2
fi
xcodebuild "${project[@]}" -configuration Debug -destination "platform=iOS Simulator,id=$device" -derivedDataPath .build/test test
xcodebuild "${project[@]}" -configuration Release -destination 'generic/platform=iOS' -derivedDataPath .build/release CODE_SIGNING_ALLOWED=NO build
