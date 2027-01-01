#!/bin/bash
# The app's permanent identity (docs/app-store.md). Looks into a built app.
set -euo pipefail
app="$1"
failed=0
expect() {
  local got
  got="$(plutil -extract "$1" raw -o - "$app/Info.plist" 2>/dev/null || echo "(missing)")"
  if [ "$got" = "$2" ]; then echo "ok    $1 = $got"; else echo "WRONG $1 = $got, should be $2"; failed=1; fi
}
expect CFBundleIdentifier com.avgen.app
expect CFBundleDisplayName "AV Gen"
expect UIDeviceFamily.0 1
expect UIDeviceFamily.1 2
expect MinimumOSVersion 26.0
expect NSLocalNetworkUsageDescription "AV Gen finds your Mac on this network and connects to it."
expect NSBonjourServices.0 _avgen-remote._tcp
[ -f "$app/PrivacyInfo.xcprivacy" ] && echo "ok    privacy manifest" || { echo "WRONG no privacy manifest"; failed=1; }
exit $failed
