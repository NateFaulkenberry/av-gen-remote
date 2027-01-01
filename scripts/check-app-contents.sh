#!/bin/bash
# The kit's test keys must never be in the app (K14).
set -euo pipefail
app="$1"
[ -d "$app" ] || { echo "No app at $app"; exit 2; }
if find "$app" -name '*.json' -o -name '*.jsonl' | grep -q .; then echo "JSON files in the app:"; find "$app" -name '*.json*'; exit 1; fi
for file in remote-kit/vectors/*.json; do
  for key in $(sed -nE 's/.*"(test_private|secret)" *: *"([^"]+)".*/\2/p' "$file" | sort -u); do
    if grep -rqF -- "$key" "$app"; then echo "A test key from $file is in the app"; exit 1; fi
  done
done
echo "No test keys in $app"
