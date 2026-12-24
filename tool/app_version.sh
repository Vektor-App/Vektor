#!/usr/bin/env bash
# The version name and the versionCode of the apps from a release tag.
# A later tag has a higher code, the limit of Google is 2100000000.
# Example: tool/app_version.sh v0.10.0 prints "0.10.0 10000"
set -euo pipefail

tag="${1:?a tag like v1.2.3}"
number='(0|[1-9][0-9]{0,2})'
if [[ ! "$tag" =~ ^v$number\.$number\.$number$ ]]; then
  echo "$tag is not a tag like v1.2.3 with numbers up to 999" >&2; exit 1
fi

code=$((BASH_REMATCH[1] * 1000000 + BASH_REMATCH[2] * 1000 + BASH_REMATCH[3]))
if [ "$code" -eq 0 ]; then
  echo "$tag has no versionCode, Android starts at 1" >&2; exit 1
fi

echo "${tag#v} $code"
