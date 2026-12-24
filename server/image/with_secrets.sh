#!/bin/sh
# Runs a command with the secrets of Infisical in its environment. Expects
# INFISICAL_API_URL, INFISICAL_PROJECT_ID, INFISICAL_UNIVERSAL_AUTH_CLIENT_ID
# and INFISICAL_UNIVERSAL_AUTH_CLIENT_SECRET. The command does not get the
# credentials of Infisical.
set -eu

INFISICAL_TOKEN="$(infisical login --method=universal-auth --plain --silent)"
export INFISICAL_TOKEN
unset INFISICAL_UNIVERSAL_AUTH_CLIENT_ID INFISICAL_UNIVERSAL_AUTH_CLIENT_SECRET

exec infisical run --silent --env=prod -- env -u INFISICAL_TOKEN "$@"
