#!/usr/bin/env bash
# Checks the main Android manifest and the data extraction rules (T-I9).
# Example: tool/check_android_sources.sh [path to the repository]
set -euo pipefail

root="${1:-$(cd "$(dirname "$0")/.." && pwd)}"

python3 -I - "$root/app/android/app/src/main" <<'PYTHON'
import sys
import xml.etree.ElementTree as ET

ANDROID = "{http://schemas.android.com/apk/res/android}"
ATTRIBUTES = {
    "allowBackup": "false",
    "fullBackupContent": "false",
    "dataExtractionRules": "@xml/data_extraction_rules",
}
DOMAINS = (
    "root", "file", "database", "sharedpref", "external",
    "device_root", "device_file", "device_database", "device_sharedpref",
)

manifest = ET.parse(f"{sys.argv[1]}/AndroidManifest.xml").getroot()
rules = ET.parse(f"{sys.argv[1]}/res/xml/data_extraction_rules.xml").getroot()
errors = []

for name, value in ATTRIBUTES.items():
    if manifest.find("application").get(ANDROID + name) != value:
        errors.append(f'android:{name}="{value}" is missing')

if sum(e.get(ANDROID + "exported") == "true" for e in manifest.iter()) != 1:
    errors.append("Only the launcher activity may be exported")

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
