#!/bin/bash
# The kit's test client, unchanged, over our own connection (K13). Needs the stand-in that check-kit.sh builds.
set -euo pipefail
cd "$(dirname "$0")/.."
standin="$PWD/build/standin/debug/standin"
[ -x "$standin" ] || swift build --package-path remote-kit/standin --scratch-path "$PWD/build/standin" -q
swift build --package-path Tools/KitChecks --scratch-path "$PWD/build/kitchecks" -q
ln -sf "$standin" build/kitchecks/debug/standin
build/kitchecks/debug/testclient
