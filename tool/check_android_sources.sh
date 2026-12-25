#!/usr/bin/env bash
# Checks the main Android manifest and the data extraction rules (T-I9).
# Example: tool/check_android_sources.sh [path to the repository]
set -euo pipefail

root="${1:-$(cd "$(dirname "$0")/.." && pwd)}"

python3 -I - "$root" <<'PYTHON'
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

ANDROID = "{http://schemas.android.com/apk/res/android}"
# With the permission that others need to start it.
EXPORTED = {
    ("activity", ".MainActivity"): None,
    ("service", ".VektorListenerService"):
        "android.permission.BIND_NOTIFICATION_LISTENER_SERVICE",
}
ATTRIBUTES = {
    "allowBackup": "false",
    "fullBackupContent": "false",
    "dataExtractionRules": "@xml/data_extraction_rules",
}
DOMAINS = (
    "root", "file", "database", "sharedpref", "external",
    "device_root", "device_file", "device_database", "device_sharedpref",
)

root = Path(sys.argv[1])
sources = root / "app/android/app/src"
rules_path = sources / "main/res/xml/data_extraction_rules.xml"
manifest = ET.parse(sources / "main/AndroidManifest.xml").getroot()
rules = ET.parse(rules_path).getroot()
errors = []

for name, value in ATTRIBUTES.items():
    if manifest.find("application").get(ANDROID + name) != value:
        errors.append(f'android:{name}="{value}" is missing')

for e in manifest.iter():
    name = e.get(ANDROID + "name")
    exported = e.get(ANDROID + "exported") not in (None, "false")
    if not exported:
        continue

    if (e.tag, name) not in EXPORTED:
        errors.append(f"exported {e.tag} {name} is not in the allowlist")
    elif EXPORTED[e.tag, name] not in (None, e.get(ANDROID + "permission")):
        errors.append(
            f"exported {e.tag} {name} must be protected by {EXPORTED[e.tag, name]}"
        )

# A resource qualifier or a build type would replace the checked file.
for path in sorted(sources.rglob("data_extraction_rules.xml")):
    if path != rules_path:
        errors.append(f"{path.relative_to(root)} overrides the rules")

for section in ("cloud-backup", "device-transfer"):
    excluded = {
        e.get("domain")
        for e in rules.iterfind(f"{section}/exclude")
        if e.get("path") == "."
    }
    for domain in DOMAINS:
        if domain not in excluded:
            errors.append(f"{section} must exclude {domain}")

for error in errors:
    print(error, file=sys.stderr)
sys.exit(1 if errors else 0)
PYTHON
