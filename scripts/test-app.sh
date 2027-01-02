#!/bin/bash
# The app's UI tests on one simulator, against real stand-ins: scripts/test-app.sh "iPhone 18 Pro" [OS] [more for xcodebuild]
set -euo pipefail
cd "$(dirname "$0")/.."
device="$1"; os="${2:-latest}"; shift; [ $# -gt 0 ] && shift
[ -x build/standin/debug/standin ] || swift build --package-path remote-kit/standin --scratch-path "$PWD/build/standin" -q
# A port of its own for each device, so that two can run at the same time.
port=$((47200 + $(printf '%s' "$device" | cksum | cut -d' ' -f1) % 500))
python3 scripts/standin-helper.py "$port" & helper=$!
trap 'kill "$helper" 2>/dev/null || true' EXIT
name="$(printf '%s' "$device" | tr -cd 'A-Za-z0-9')"
rm -rf "build/App-$name.xcresult" "build/App-$name-again.xcresult"
# After a failure Xcode makes a report of the whole system. A job on GitHub stood still for 22 minutes at that point. Pictures and logs stay.
run() {
  TEST_RUNNER_STANDIN_PORT="$port" xcodebuild test -project App/AVGenRemote.xcodeproj -scheme AVGenRemote \
    -destination "platform=iOS Simulator,OS=$os,name=$device" -derivedDataPath "build/dd-$name" -collect-test-diagnostics never -resultBundlePath "$@"
}
run "build/App-$name.xcresult" "$@" && exit
code=$?
again="$(scripts/stuck-closing.py "build/App-$name.xcresult" || true)"
[ -n "$again" ] || exit "$code"
echo "warning: the test tool didn't notice that the app had closed. Once more: $again"
# No quotes: one argument for each line.
run "build/App-$name-again.xcresult" $again
