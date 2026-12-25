#!/bin/bash
# Run from a Mac with Xcode 15 or later and Python 3.
set -euo pipefail
cd "$(dirname "$0")"
SRC=$PWD
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
cd "$WORK"
SDK="$(xcrun --sdk iphoneos --show-sdk-path)"
compile() {
  xcrun --sdk iphoneos clang -target arm64-apple-ios17.0 -isysroot "$SDK" \
    -Os -fobjc-arc -fblocks -Wl,-dead_strip -Wl,-no_adhoc_codesign \
    -framework Foundation -framework UIKit -framework MapKit "$@"
}
compile "$SRC/CarStudio.m" -framework CoreLocation -framework CoreMotion \
   -framework WebKit -framework AVFAudio -framework UniformTypeIdentifiers -o CarStudio
compile "$SRC/Locate.m" -fapplication-extension -Wl,-e,_NSExtensionMain -o CarStudioLocate
python3 "$SRC/package.py" "$SRC/../CarStudio"
cp CarStudio.ipa "$SRC/CarStudio.ipa"
