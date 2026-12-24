#!/usr/bin/env bash
# Builds the release macOS app of the last commit without patrol (T-I13), in a
# temporary copy, and packs it.
# Example: tool/build_macos.sh 0.10.0 10000 vektor.zip
set -euo pipefail

name="${1:?a version name}"
code="${2:?a build number}"
archive="$(cd "$(dirname "${3:?a file for the archive}")" && pwd)/$(basename "$3")"
root="$(cd "$(dirname "$0")/.." && pwd)"
copy="$(mktemp -d)"
trap 'rm -rf "$copy"' EXIT

git -C "$root" archive HEAD | tar -x -C "$copy"
cd "$copy/app"

sed -i '' '/^  patrol: /d' pubspec.yaml
flutter pub get
# Only what patrol has brought may go, the rest stays at the locked versions.
changes="$(diff "$root/pubspec.lock" ../pubspec.lock || [ $? -eq 1 ])"
if grep '^>' <<< "$changes"; then
  echo "pubspec.lock has got other packages" >&2; exit 1
fi

flutter build macos --release --build-name "$name" --build-number "$code"

app="build/macos/Build/Products/Release/vektor.app"
if [ ! -x "$app/Contents/MacOS/vektor" ]; then
  echo "$app has no binary" >&2; exit 1
fi
found="$(grep -rl Patrol "$app" || [ $? -eq 1 ])"
if [ -n "$found" ]; then
  echo "The app contains code of patrol: $found" >&2; exit 1
fi
# With get-task-allow another program can attach to the app as a debugger.
entitlements="$(codesign -d --entitlements - "$app")"
if [[ "$entitlements" != *app-sandbox* || "$entitlements" == *get-task-allow* ]]; then
  echo "Unexpected entitlements: $entitlements" >&2; exit 1
fi

ditto -c -k --keepParent "$app" "$archive"
