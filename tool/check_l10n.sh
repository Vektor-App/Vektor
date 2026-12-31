#!/usr/bin/env bash
# Checks that every text is in every language (S-3f, AC-176) and that the
# generated Dart files match the .arb files. Works on a copy, so a check in
# parallel never sees half-written files.
# Example: tool/check_l10n.sh [path to the repository]
set -euo pipefail

root="${1:-$(cd "$(dirname "$0")/.." && pwd)}"
copy="$(mktemp -d)"
trap 'rm -rf "$copy"' EXIT

mkdir -p "$copy/lib/l10n" "$copy/.dart_tool"
cp "$root/app/l10n.yaml" "$copy/"
cp "$root"/app/lib/l10n/*.arb "$copy/lib/l10n/"
cat >"$copy/pubspec.yaml" <<'YAML'
name: l10n_check
environment:
  sdk: ^3.14.0
flutter:
  generate: true
YAML

(cd "$copy" && flutter gen-l10n >/dev/null)

python3 -I - "$copy" <<'PYTHON'
import json
import sys
from pathlib import Path

copy = Path(sys.argv[1])
arb = copy / "lib/l10n"
missing = json.loads((copy / ".dart_tool/untranslated.json").read_text())


def texts_in(language):
    texts = json.loads((arb / f"app_{language}.arb").read_text())
    return {key: text for key, text in texts.items() if not key.startswith("@")}


# gen-l10n does not report an empty text and one that only the template lacks.
languages = {language: texts_in(language) for language in ("en", "ru", "uk")}
every_key = {key for texts in languages.values() for key in texts}
for language, texts in languages.items():
    if keys := sorted(key for key in every_key if not texts.get(key, "").strip()):
        missing[language] = keys

for language, texts in missing.items():
    print(f"No {language} text for: {', '.join(texts)}", file=sys.stderr)
sys.exit(1 if missing else 0)
PYTHON

if ! diff -r "$root/app/lib/l10n" "$copy/lib/l10n"; then
  echo "Run: (cd app && flutter gen-l10n)" >&2
  exit 1
fi
