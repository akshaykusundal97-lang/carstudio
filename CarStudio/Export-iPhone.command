#!/bin/bash
# Interactive macOS export, using the account already configured in Xcode.
set -euo pipefail
cd "$(dirname "$0")"
if [[ "$(uname -s)" != Darwin ]] || ! xcodebuild -version; then
    echo "A Mac with full Xcode selected is required for iOS device signing." >&2
    exit 2
fi
printf 'Apple Developer Team ID (10 characters): '
read -r team
[[ "$team" =~ ^[A-Z0-9]{10}$ ]] || { echo "Invalid team ID." >&2; exit 2; }
printf 'Unique app identifier (for example com.mycompany.CarStudio): '
read -r app
[[ "$app" =~ ^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$ && "$app" != com.example.* ]] || { echo "Enter your registered bundle identifier." >&2; exit 2; }
printf 'Type 1 for a registered iPhone or 2 for App Store Connect/TestFlight: '
read -r mode
case "$mode" in
  1) method=release-testing ;;
  2) method=app-store-connect ;;
  *) exit 2 ;;
esac
mkdir -p "$HOME/Downloads"
out="$(mktemp -d "$HOME/Downloads/CarStudio-XXXXXXXX")"
trap 'echo "Export stopped. Check the Xcode messages above. Files are in $out." >&2' ERR
cat > "$out/options.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
  <key>method</key><string>$method</string>
  <key>destination</key><string>export</string>
  <key>signingStyle</key><string>automatic</string>
  <key>teamID</key><string>$team</string>
  <key>manageAppVersionAndBuildNumber</key><false/>
</dict></plist>
PLIST
xcodebuild -project CarStudio.xcodeproj -scheme CarStudio -configuration Release \
  -destination 'generic/platform=iOS' -archivePath "$out/CarStudio.xcarchive" \
  DEVELOPMENT_TEAM="$team" STUDIO_ID="$app" CODE_SIGN_STYLE=Automatic \
  -allowProvisioningUpdates archive
xcodebuild -exportArchive -archivePath "$out/CarStudio.xcarchive" \
  -exportPath "$out/Export" -exportOptionsPlist "$out/options.plist" -allowProvisioningUpdates
ipa="$(find "$out/Export" -type f -name '*.ipa' -print -quit)"
[[ -n "$ipa" ]] || { echo "No IPA was produced." >&2; exit 1; }
check="$(mktemp -d)"
trap 'rm -rf "$check"' EXIT
ditto -x -k "$ipa" "$check"
application="$check/Payload/CarStudio.app"
widget="$application/PlugIns/CarStudioWidget.appex"
for product in "$application" "$widget"; do
  test -d "$product"
  codesign --verify --strict "$product"
done
test "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$application/Info.plist")" = "$app"
test "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$widget/Info.plist")" = "$app.Widget"
echo "Verified app and widget signatures in $ipa"
if [[ "$mode" == 1 ]]; then
  echo "Install on a registered iPhone with Apple Configurator or Xcode."
else
  echo "Upload the IPA using Transporter, then use App Store Connect to invite TestFlight testers."
fi
open -R "$ipa"
