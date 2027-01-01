#!/bin/bash
# The kit's own checks: its vectors, and its test client against its stand-in. About a minute.
set -euo pipefail
cd "$(dirname "$0")/../remote-kit/standin"
build="${1:-../../build/standin}"
swift build --scratch-path "$build" -q
"$build/debug/make-vectors" --check ../vectors
"$build/debug/testclient"
