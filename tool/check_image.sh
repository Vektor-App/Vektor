#!/usr/bin/env bash
# Checks a built server image on TEST_DATABASE_URL: the server answers, the
# entrypoint restarts and stops it, vektor-admin works, and the client secret
# stays hidden. A stand-in replaces the Infisical CLI.
# Example: tool/check_image.sh vektor-server
set -euo pipefail

image="${1:?image name is required}"
: "${TEST_DATABASE_URL:?is not set}"
case "${TEST_DATABASE_URL%%\?*}" in
  *_test) ;;
  *) echo "The database in TEST_DATABASE_URL must end with _test" >&2; exit 1 ;;
esac
# From a container the database of the host has another address.
database="${TEST_DATABASE_URL/127.0.0.1/host.docker.internal}"
secret=check-client-secret

dir="$(mktemp -d)"
container=

remove() {
  if [ -n "$container" ]; then docker rm -f "$container" >/dev/null; fi
  container=
}

finish() {
  status=$?
  if [ "$status" -ne 0 ] && [ -n "$container" ]; then
    echo "Container log:" >&2
    docker logs -t "$container" >&2
  fi
  remove
  rm -rf "$dir"
}
trap finish EXIT

fail() {
  echo "FAILED: $*" >&2
  exit 1
}

# Waits up to 60 s: the image may run through emulation.
wait_for() {
  for _ in $(seq 300); do
    if "$@"; then return; fi
    sleep 0.2
  done
  fail "timed out: $*"
}

start() {
  container="$(docker run -d --platform linux/amd64 -p 127.0.0.1::3000 \
    --add-host host.docker.internal:host-gateway -e VEKTOR_HTTP_PORT=3000 "$@")"
}

host_port() { docker port "$container" 3000 | sed -n 's/^127.0.0.1://p'; }

is_up() {
  [ "$(curl -s -m 5 "http://127.0.0.1:$(host_port)/health")" = '{"status":"up"}' ]
}

has_started_times() {
  [ "$(docker logs "$container" 2>&1 | grep -c 'listening on port')" -eq "$1" ]
}

stop() {
  docker stop -t 30 "$container" >/dev/null
  [ "$(docker inspect -f '{{.State.ExitCode}}' "$container")" -eq 0 ] \
    || fail "the container did not stop by itself"
}

# Stops the container and expects a clean end of the server.
stop_server() {
  stop
  docker logs "$container" 2>&1 | grep 'stopping' >/dev/null \
    || fail "SIGTERM did not reach the server"
}

# Prints the time of the n-th log line with the text.
time_of() {
  docker logs -t "$container" 2>&1 | grep "$1" | sed -n "$2p" | cut -d' ' -f1
}

# Whether at least so many seconds lie between two times of Docker.
is_apart() {
  python3 - "$@" <<'PYTHON'
import datetime, sys

start, end = (
    datetime.datetime.fromisoformat(time[:26].rstrip("Z") + "+00:00")
    for time in sys.argv[2:]
)
sys.exit((end - start).total_seconds() < float(sys.argv[1]))
PYTHON
}

echo "The server without the entrypoint"
start --entrypoint /app/bin/server -e DATABASE_URL="$database" "$image"
wait_for is_up
curl -fsS "http://127.0.0.1:$(host_port)/" | grep flutter_bootstrap >/dev/null \
  || fail "the web build is not served"
# A missing file is index.html.
curl -fsSI "http://127.0.0.1:$(host_port)/parse_worker.js" | grep -i '^content-type:.*javascript' >/dev/null \
  || fail "the web build has no parse_worker.js"
stop_server
remove

cat >"$dir/infisical" <<'FAKE'
#!/bin/sh
case "$*" in
  *check-client-secret* | *check-token*) echo "A credential is an argument" >&2; exit 1 ;;
esac
case "$1" in
  login)
    [ "$INFISICAL_UNIVERSAL_AUTH_CLIENT_ID" = check-client-id ] || exit 1
    if [ "$INFISICAL_UNIVERSAL_AUTH_CLIENT_SECRET" != check-client-secret ]; then
      echo "login refused" >&2
      exit 1
    fi
    echo check-token
    ;;
  run)
    [ "$INFISICAL_TOKEN" = check-token ] || exit 1
    [ "$INFISICAL_PROJECT_ID" = check-project ] || exit 1
    while [ "$1" != -- ]; do shift; done
    shift
    DATABASE_URL="$(cat /check/database)" exec "$@"
    ;;
esac
FAKE
echo "$database" >"$dir/database"
chmod 755 "$dir" "$dir/infisical"

start_entrypoint() {
  start -v "$dir:/check:ro" -v "$dir/infisical:/usr/local/bin/infisical:ro" \
    -e INFISICAL_API_URL=http://infisical.invalid \
    -e INFISICAL_PROJECT_ID=check-project \
    -e INFISICAL_UNIVERSAL_AUTH_CLIENT_ID=check-client-id \
    -e INFISICAL_UNIVERSAL_AUTH_CLIENT_SECRET="$1" "$image"
}

echo "A refused login"
start_entrypoint wrong-secret
is_refused_twice() {
  [ "$(docker logs "$container" 2>&1 | grep -c 'login refused')" -ge 2 ]
}
wait_for is_refused_twice
is_apart 5 "$(time_of 'login refused' 1)" "$(time_of 'login refused' 2)" \
  || fail "the login was tried again in less than 5 s"
stop
remove

echo "The server under the entrypoint"
start_entrypoint "$secret"
wait_for is_up

[ "$(docker exec "$container" id -u)" -ne 0 ] || fail "the image runs as root"

# shellcheck disable=SC2016
server_pid="$(docker exec "$container" sh -c '
  for p in /proc/[0-9]*; do
    tr "\0" "\n" <"$p/cmdline" 2>/dev/null | grep -qx /app/bin/server && echo "${p#/proc/}"
  done; true')"
[ "$(wc -w <<<"$server_pid")" -eq 1 ] || fail "expected one server process: $server_pid"
environment="$(docker exec "$container" cat "/proc/$server_pid/environ" | tr '\0' '\n')"
grep -q '^DATABASE_URL=' <<<"$environment" || fail "the server has no DATABASE_URL"
! grep -qE "$secret|check-token" <<<"$environment" \
  || fail "a credential is in the environment of the server"
arguments="$(docker top "$container" -eo pid,args)"
grep -q /app/bin/server <<<"$arguments" || fail "ps does not show the server"
! grep -qE "$secret|check-token" <<<"$arguments" || fail "ps shows a credential"

echo "vektor-admin"
login="check-$(date +%s)-$$"
# Like `pct exec`, without the environment of the container.
admin() { docker exec "$container" env -i PATH=/usr/local/bin:/usr/bin:/bin vektor-admin "$@"; }
admin create-user "$login" >/dev/null
admin list-users >"$dir/users"
grep -q "$login" "$dir/users" || fail "vektor-admin does not list the new user"
# Another user may not read the environment of PID 1.
if docker exec -u nobody "$container" vektor-admin list-users >"$dir/refused" 2>&1; then
  fail "vektor-admin worked without the machine identity"
fi
grep -q 'vektor-admin: cannot read /proc/1/environ' "$dir/refused" \
  || fail "vektor-admin does not say why it failed: $(cat "$dir/refused")"

echo "Restart after an exit"
docker exec "$container" sh -c "kill $server_pid"
wait_for has_started_times 2
is_apart 5 "$(time_of 'stopping' 1)" "$(time_of 'listening on port' 2)" \
  || fail "the server was started again in less than 5 s"
wait_for is_up

echo "SIGTERM with an open request"
# Announces a body that never comes, so the server waits before it cuts it.
exec 3<>"/dev/tcp/127.0.0.1/$(host_port)"
printf 'POST /v1/commands HTTP/1.1\r\nHost: localhost\r\nContent-Length: 10\r\n\r\n' >&3
is_request_open() { docker logs "$container" 2>&1 | grep 'POST /v1/commands' >/dev/null; }
wait_for is_request_open
stop_server
exec 3>&-
stopping_at="$(time_of 'stopping' 2)"
finished_at="$(docker inspect -f '{{.State.FinishedAt}}' "$container")"
# The server cuts the request after 5 s. The log line comes a little later.
is_apart 4.5 "$stopping_at" "$finished_at" \
  || fail "the entrypoint did not wait for the server"
! is_apart 8 "$stopping_at" "$finished_at" \
  || fail "the entrypoint went on after the end of the server"
has_started_times 2 || fail "the server was started again after SIGTERM"

log="$(docker logs "$container" 2>&1)"
! grep -qE "$secret|check-token" <<<"$log" \
  || fail "the log shows a credential"

echo "The image is fine"
