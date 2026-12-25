#!/usr/bin/env bash
# Compiles app/web/parse_worker.dart. Runs before every `flutter build web`,
# which copies the result into the build.
# Example: tool/build_parse_worker.sh
# For the tests in Chrome: tool/build_parse_worker.sh app/test/parse/parse_worker.js
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
output="$root/${1:-app/web/parse_worker.js}"

# The compiler also leaves a list of source files with their full paths, which
# must not get into the build.
dir="$(mktemp -d)"
trap 'rm -rf "$dir"' EXIT

(cd "$root/app" && dart compile js -O2 --no-source-maps \
  -o "$dir/parse_worker.js" web/parse_worker.dart)
mv "$dir/parse_worker.js" "$output"

# The worker looks for them next to itself.
if [ "$(dirname "$output")" != "$root/app/web" ]; then
  cp "$root/app/web/pdfium.js" "$root/app/web/pdfium.wasm" "$(dirname "$output")"
fi
