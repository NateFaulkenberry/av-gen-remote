#!/bin/bash
# Archives the app and, if asked, makes the IPA and uploads it to App Store Connect.
#
#   scripts/release.sh --unsigned 1.0.0   archive without signing: only proves that the release version builds
#   scripts/release.sh --ipa 1.0.0        signed archive and IPA; nothing leaves this Mac but the signing requests to Apple
#   scripts/release.sh --upload 1.0.0     the same, then upload
#
# Signing is automatic. On a Mac it uses the account in Xcode. In CI it uses an App Store Connect key:
# ASC_KEY_PATH, ASC_KEY_ID and ASC_ISSUER_ID.
set -euo pipefail
cd "$(dirname "$0")/.."
mode="${1:-}"; version="${2:-}"
case "$mode" in --unsigned|--ipa|--upload) ;; *) sed -n '2,11p' "$0"; exit 2 ;; esac
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "The version must look like 1.0.0"; exit 2; }
if [ "$mode" != --unsigned ] && [ -n "$(git status --porcelain)" ]; then echo "There are changes that are not committed."; exit 1; fi

build="$(date -u +%Y%m%d%H%M)" # always higher than the last one, on any machine
out="build/release/$version-$build"; archive="$out/AVGenRemote.xcarchive"
mkdir -p "$out"
signing=(-allowProvisioningUpdates)
if [ -n "${ASC_KEY_PATH:-}" ]; then
  signing+=(-authenticationKeyPath "$ASC_KEY_PATH" -authenticationKeyID "$ASC_KEY_ID" -authenticationKeyIssuerID "$ASC_ISSUER_ID")
fi
[ "$mode" = --unsigned ] && signing=(CODE_SIGNING_ALLOWED=NO)

xcodebuild archive -quiet -project App/AVGenRemote.xcodeproj -scheme AVGenRemote -destination 'generic/platform=iOS' \
  -derivedDataPath build/release/dd -archivePath "$archive" MARKETING_VERSION="$version" CURRENT_PROJECT_VERSION="$build" "${signing[@]}"
app="$archive/Products/Applications/AVGenRemote.app"
./scripts/check-app-identity.sh "$app"
./scripts/check-app-contents.sh "$app"
echo "Archived $version ($build): $archive"
[ "$mode" = --unsigned ] && exit 0

xcodebuild -exportArchive -archivePath "$archive" -exportOptionsPlist App/ExportOptions-ipa.plist -exportPath "$out/ipa" "${signing[@]}"
[ "$mode" = --ipa ] && exit 0
xcodebuild -exportArchive -archivePath "$archive" -exportOptionsPlist App/ExportOptions-upload.plist -exportPath "$out/upload" "${signing[@]}"
echo "Uploaded $version ($build). Apple processes it before it shows in TestFlight."
