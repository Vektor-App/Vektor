#!/usr/bin/env bash
# Runs Patrol tests on the connected Android device. Every local address passed
# as --dart-define is opened to the device. Needs adb and patrol_cli on PATH.
# Example: tool/with_server.sh tool/e2e_android.sh integration_test/android/smoke_test.dart
set -euo pipefail

export PATROL_ANALYTICS_ENABLED=false
cd "$(dirname "$0")/../app"

target="${1:?the test file or directory, relative to app/}"
shift

for argument in "$@"; do
  case "$argument" in
    --dart-define=*=http://localhost:*)
      adb reverse "tcp:${argument##*:}" "tcp:${argument##*:}"
      ;;
  esac
done

# patrol leaves the generated entrypoint among the sources.
trap 'rm -f integration_test/android/test_bundle.dart' EXIT

device="$(adb get-serialno)"
patrol test --device "$device" --target "$target" "$@"
