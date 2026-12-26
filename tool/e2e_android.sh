#!/usr/bin/env bash
# Runs Patrol tests on the connected Android device. Every local address passed
# as --dart-define is opened to the device. Needs adb and patrol_cli on PATH.
# The app of tool/notification_poster is installed: it plays the bank.
# Example: tool/with_server.sh tool/e2e_android.sh integration_test/android/smoke_test.dart
set -euo pipefail

export PATROL_ANALYTICS_ENABLED=false
cd "$(dirname "$0")/../app"
poster=../tool/notification_poster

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

android/gradlew --project-dir "$poster" --no-daemon --quiet assembleDebug
adb install -r -g "$poster/build/outputs/apk/debug/notification_poster-debug.apk"

# After `sys.boot_completed` the system still starts its apps for minutes, and
# everything takes many times longer. It is ready when nobody waits for a
# broadcast and most of the CPU has been free for 15 s.
# shellcheck disable=SC2016
adb shell '
  if ! timeout 300 am wait-for-broadcast-idle > /dev/null; then
    echo "The device is still sending broadcasts after 5 minutes." >&2
    exit 1
  fi
  free=0
  for i in $(seq 120); do
    read -r _ u n s idle w q o _ < /proc/stat
    before=$((u + n + s + idle + w + q + o)) idleBefore=$idle
    sleep 5
    read -r _ u n s idle w q o _ < /proc/stat
    share=$((100 * (idle - idleBefore) / (u + n + s + idle + w + q + o - before)))
    if [ $share -ge 60 ]; then free=$((free + 1)); else free=0; fi
    [ $free -ge 3 ] && echo "The device is ready." && exit 0
  done
  echo "The device is still busy after 10 minutes: $share % of the CPU is free." >&2
  exit 1
'

device="$(adb get-serialno)"
patrol test --device "$device" --target "$target" "$@"
