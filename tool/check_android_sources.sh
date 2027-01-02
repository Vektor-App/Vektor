#!/usr/bin/env bash
# Checks the main Android manifest and the data extraction rules (T-I9, T-I10).
# Example: tool/check_android_sources.sh [path to the repository]
set -euo pipefail

root="${1:-$(cd "$(dirname "$0")/.." && pwd)}"

python3 -I - "$root" <<'PYTHON'
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

ANDROID = "{http://schemas.android.com/apk/res/android}"
# The icons (D-22), with what is on in a new installation.
ICONS = {
    ".MainActivity": "true",
    ".IconSea": "false",
    ".IconForest": "false",
    ".IconGraphite": "false",
}
ACTIVITY = ".VektorActivity"
LAUNCHER = [
    ("action", "android.intent.action.MAIN"),
    ("category", "android.intent.category.LAUNCHER"),
]
# With the permission that others need to start it.
EXPORTED = {
    **{("activity-alias", name): None for name in ICONS},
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


def filters(component):
    return [
        sorted((e.tag, e.get(ANDROID + "name") or "") for e in intent_filter)
        for intent_filter in component.iterfind("intent-filter")
    ]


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
    is_icon = e.tag == "activity-alias" and name in ICONS
    if not is_icon and any(set(LAUNCHER) <= set(f) for f in filters(e)):
        errors.append(f"{e.tag} {name} must not have a launcher icon")

    exported = e.get(ANDROID + "exported") not in (None, "false")
    if not exported:
        continue

    if (e.tag, name) not in EXPORTED:
        errors.append(f"exported {e.tag} {name} is not in the allowlist")
    elif EXPORTED[e.tag, name] not in (None, e.get(ANDROID + "permission")):
        errors.append(
            f"exported {e.tag} {name} must be protected by {EXPORTED[e.tag, name]}"
        )

icons = {
    e.get(ANDROID + "name"): e for e in manifest.iterfind("application/activity-alias")
}
for name, enabled in ICONS.items():
    icon = icons.get(name)
    if icon is None:
        errors.append(f"activity-alias {name} is missing")
        continue

    for key, value in {
        "enabled": enabled, "exported": "true", "targetActivity": ACTIVITY,
    }.items():
        if icon.get(ANDROID + key) != value:
            errors.append(f'activity-alias {name} must have android:{key}="{value}"')
    if filters(icon) != [LAUNCHER]:
        errors.append(
            f"activity-alias {name} must have one intent filter, MAIN and LAUNCHER"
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
