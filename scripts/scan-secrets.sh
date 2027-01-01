#!/bin/bash
# Looks for secrets in every file that git tracks. Build output is not looked at.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
copy="$(mktemp -d)"
trap 'rm -rf "$copy"' EXIT
git checkout-index --all --prefix="$copy/"
cd "$copy" && gitleaks dir . --no-banner --redact
