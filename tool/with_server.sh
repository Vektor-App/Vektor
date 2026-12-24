#!/usr/bin/env bash
# Builds and starts the server on TEST_DATABASE_URL and a free port, runs the
# command with --dart-define=VEKTOR_SERVER_URL=<url> added, stops the server.
# Example: tool/with_server.sh flutter test integration_test -d macos
set -euo pipefail

: "${TEST_DATABASE_URL:?is not set}"
case "${TEST_DATABASE_URL%%\?*}" in
  *_test) ;;
  *) echo "The database in TEST_DATABASE_URL must end with _test" >&2; exit 1 ;;
esac

server="$(cd "$(dirname "$0")/.." && pwd)/server"
mkdir -p "$server/build"
dart compile exe "$server/bin/server.dart" -o "$server/build/server"

log="$(mktemp)"
DATABASE_URL="$TEST_DATABASE_URL" VEKTOR_HTTP_PORT=0 "$server/build/server" >"$log" 2>&1 &
pid=$!

stop() {
  status=$?
  kill "$pid" 2>/dev/null || true
  # The server stops within 8 s (limits.dart).
  for _ in $(seq 100); do
    kill -0 "$pid" 2>/dev/null || break
    sleep 0.1
  done
  kill -9 "$pid" 2>/dev/null || true
  wait "$pid" 2>/dev/null || true
  if [ "$status" -ne 0 ]; then
    echo "Server log:" >&2
    cat "$log" >&2
  fi
  rm -f "$log"
}
trap stop EXIT

port=
until [ -n "$port" ]; do
  kill -0 "$pid" 2>/dev/null || { echo "The server did not start" >&2; exit 1; }
  sleep 0.1
  port="$(sed -n 's/.*listening on port \([0-9]*\)$/\1/p' "$log")"
done

"$@" "--dart-define=VEKTOR_SERVER_URL=http://localhost:$port"
