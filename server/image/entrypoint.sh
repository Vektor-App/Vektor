#!/bin/sh
# PID 1 of the container. Proxmox does not restart it, so the server is
# started again here, 5 s after an exit. SIGTERM ends the server and the loop.

child=
is_stopping=

stop() {
  is_stopping=1
  [ -z "$child" ] || kill "$child" 2>/dev/null
}
trap stop TERM

run() {
  "$@" &
  child=$!
  # The signal may have come before the child was known.
  [ -z "$is_stopping" ] || kill "$child" 2>/dev/null

  # A signal interrupts wait, the child may need some seconds more.
  while kill -0 "$child" 2>/dev/null; do
    wait "$child"
  done
  child=
}

while [ -z "$is_stopping" ]; do
  run /app/with_secrets.sh /app/bin/server
  [ -n "$is_stopping" ] || run sleep 5
done
