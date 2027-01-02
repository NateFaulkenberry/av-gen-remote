#!/bin/bash
# The kit's test keys must never be in the app (K14), and the font licenses must be (K9).
set -euo pipefail
app="$1"
[ -d "$app" ] || { echo "No app at $app"; exit 2; }
for name in fingerprint login-signature unlock-signature approval-signature pairing-code pairing-proof; do
  if find "$app" -name "$name.json" | grep -q .; then echo "$name.json is in the app"; exit 1; fi
done
if grep -rqF test_private "$app"; then echo "test_private is in the app"; exit 1; fi
if find "$app" -name '*.json' -o -name '*.jsonl' | grep -q .; then echo "JSON files in the app:"; find "$app" -name '*.json*'; exit 1; fi
for file in remote-kit/vectors/*.json; do
  for key in $(sed -nE 's/.*"(test_private|secret)" *: *"([^"]+)".*/\2/p' "$file" | sort -u); do
    if grep -rqF -- "$key" "$app"; then echo "A test key from $file is in the app"; exit 1; fi
  done
done
echo "No test keys in $app"
"$(dirname "$0")/licenses.py" --check "$app"
