#!/usr/bin/env bash
# Builds and starts the server on TEST_DATABASE_URL and a free port, and next to
# it the seed server of the tests (server/test/support/seed_server.dart), runs
# the command with --dart-define=VEKTOR_SERVER_URL=<url> and
# --dart-define=VEKTOR_SEED_URL=<url> added, stops both.
# Example: tool/with_server.sh flutter test integration_test -d macos
set -euo pipefail

: "${TEST_DATABASE_URL:?is not set}"
# As isTestDatabase in server/test/support/test_database.dart: the parameter
# "database" would win over the path, and of a longer path the driver takes only
# the first part.
if [[ ! "$TEST_DATABASE_URL" =~ ^[a-z]+://[^/?#]+/[^/?#]*_test(\?[^#]*)?$ ]] ||
  [[ "$TEST_DATABASE_URL" =~ [?\&](database|[^=\&]*%[^=\&]*)(=|\&|$) ]]; then
  echo "TEST_DATABASE_URL must name a database that ends with _test" >&2
  exit 1
fi

server="$(cd "$(dirname "$0")/.." && pwd)/server"
mkdir -p "$server/build"
dart compile exe "$server/bin/server.dart" -o "$server/build/server"
dart compile exe "$server/test/support/seed_server.dart" -o "$server/build/seed_server"

logs="$(mktemp -d)"
pids=()

stop() {
  status=$?
  # The server stops within 8 s (limits.dart).
  for pid in ${pids[@]+"${pids[@]}"}; do
    kill "$pid" 2>/dev/null || true
  done
  for pid in ${pids[@]+"${pids[@]}"}; do
    for _ in $(seq 100); do
      kill -0 "$pid" 2>/dev/null || break
      sleep 0.1
    done
    kill -9 "$pid" 2>/dev/null || true
    wait "$pid" 2>/dev/null || true
  done
  if [ "$status" -ne 0 ]; then
    for name in server seed_server; do
      echo "Log of $name:" >&2
      cat "$logs/$name" >&2 || true
    done
  fi
  rm -rf "$logs"
}
trap stop EXIT

# Starts build/<name> and sets port to the one it listens on.
start() {
  "$server/build/$1" >"$logs/$1" 2>&1 &
  pids+=($!)

  port=
  until [ -n "$port" ]; do
    kill -0 "${pids[${#pids[@]}-1]}" 2>/dev/null || { echo "$1 did not start" >&2; exit 1; }
    sleep 0.1
    port="$(sed -n 's/.*listening on port \([0-9]*\)$/\1/p' "$logs/$1")"
  done
}

DATABASE_URL="$TEST_DATABASE_URL" VEKTOR_HTTP_PORT=0 start server
server_port=$port
# After the server, which creates the tables.
start seed_server

"$@" "--dart-define=VEKTOR_SERVER_URL=http://localhost:$server_port" \
  "--dart-define=VEKTOR_SEED_URL=http://localhost:$port"
