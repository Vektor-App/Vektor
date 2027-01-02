#!/usr/bin/env bash
# Checks the merged manifest of a release APK (T-I9, T-I10), its native libraries
# and size (D-24) and, for a release tag, its version.
# Example: tool/check_apk_manifest.sh [path to the APK]
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
apk="${1:-$root/app/build/app/outputs/flutter-apk/app-release.apk}"
manifest="$("${ANDROID_HOME:?is not set}/cmdline-tools/latest/bin/apkanalyzer" manifest print "$apk")"

MANIFEST="$manifest" APK="$apk" python3 -I - <<'PYTHON'
import os
import re
import sys
import xml.etree.ElementTree as ET
import zipfile

ANDROID = "{http://schemas.android.com/apk/res/android}"
COMPONENTS = {"activity", "activity-alias", "service", "receiver", "provider"}
PERMISSIONS = {
    "android.permission.INTERNET",
    "android.permission.POST_NOTIFICATIONS",
    # Of androidx.core, for receivers inside the app.
    "app.vektor.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION",
    # Of androidx.work.
    "android.permission.ACCESS_NETWORK_STATE",
    "android.permission.FOREGROUND_SERVICE",
    "android.permission.RECEIVE_BOOT_COMPLETED",
    "android.permission.WAKE_LOCK",
}
LISTENER = ("service", "app.vektor.VektorListenerService")
# The icons (D-22), with what is on in a new installation.
ICONS = {
    "app.vektor.MainActivity": "true",
    "app.vektor.IconSea": "false",
    "app.vektor.IconForest": "false",
    "app.vektor.IconGraphite": "false",
}
ACTIVITY = "app.vektor.VektorActivity"
LAUNCHER = [
    ("action", "android.intent.action.MAIN"),
    ("category", "android.intent.category.LAUNCHER"),
]
# With the permission that others need to start it.
EXPORTED = {
    **{("activity-alias", name): None for name in ICONS},
    LISTENER: "android.permission.BIND_NOTIFICATION_LISTENER_SERVICE",
    ("service", "androidx.work.impl.background.systemjob.SystemJobService"):
        "android.permission.BIND_JOB_SERVICE",
    ("receiver", "androidx.work.impl.diagnostics.DiagnosticsReceiver"):
        "android.permission.DUMP",
}
TEST_CODE = re.compile(r"patrol|integration_test|androidx\.test|junit", re.I)
LIBRARIES = {
    f"lib/arm64-v8a/{name}.so"
    for name in (
        "libapp", "libflutter", "libpdfium", "libsqlite3", "libpdfrx_pdfium_gate",
        "libdatastore_shared_counter",
    )
}
MAX_SIZE = 40_000_000

manifest = ET.fromstring(os.environ["MANIFEST"])
application = manifest.find("application")
errors = []


def attribute(element, name):
    return element.get(ANDROID + name)


def filters(component):
    return [
        sorted((e.tag, e.get(ANDROID + "name") or "") for e in intent_filter)
        for intent_filter in component.iterfind("intent-filter")
    ]


if manifest.get("package") != "app.vektor":
    errors.append(f"package {manifest.get('package')} is not app.vektor")
if attribute(manifest, "sharedUserId") is not None:
    errors.append("android:sharedUserId is not allowed")

permissions = {
    attribute(e, "name") for e in manifest if e.tag.startswith("uses-permission")
}
for name in ("android.permission.INTERNET", "android.permission.POST_NOTIFICATIONS"):
    if not any(
        attribute(e, "name") == name and attribute(e, "maxSdkVersion") is None
        for e in manifest.iterfind("uses-permission")
    ):
        errors.append(f"{name} is missing")
for name in sorted(permissions - PERMISSIONS):
    errors.append(f"{name} is not allowed")

for name in ("allowBackup", "fullBackupContent"):
    if attribute(application, name) != "false":
        errors.append(f"android:{name} must be false")
if attribute(application, "dataExtractionRules") is None:
    errors.append("android:dataExtractionRules is missing")

for name in ("debuggable", "testOnly", "usesCleartextTraffic"):
    if attribute(application, name) not in (None, "false"):
        errors.append(f"android:{name} is not allowed")
# The platform default is no cleartext; a network config could allow it again.
if attribute(application, "networkSecurityConfig") is not None:
    errors.append("android:networkSecurityConfig is not allowed")

exported_components = set()
for element in manifest.iter():
    name = attribute(element, "name") or ""
    if element.tag == "instrumentation" or (
        element.tag in COMPONENTS and TEST_CODE.search(name)
    ):
        errors.append(f"test component {name}")
    if element.tag not in COMPONENTS:
        continue

    is_icon = element.tag == "activity-alias" and name in ICONS
    if not is_icon and any(set(LAUNCHER) <= set(f) for f in filters(element)):
        errors.append(f"{element.tag} {name} must not have a launcher icon")

    exported = attribute(element, "exported")
    if exported is None:
        exported = "false" if element.find("intent-filter") is None else "true"
    if exported == "false":
        continue

    component = (element.tag, name)
    exported_components.add(component)
    if component not in EXPORTED:
        errors.append(f"exported {element.tag} {name} is not in the allowlist")
    elif EXPORTED[component] not in (None, attribute(element, "permission")):
        errors.append(
            f"exported {element.tag} {name} must be protected by {EXPORTED[component]}"
        )

if LISTENER not in exported_components:
    errors.append(f"{' '.join(LISTENER)} is not exported")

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

apk = os.environ["APK"]
with zipfile.ZipFile(apk) as archive:
    libraries = {name for name in archive.namelist() if name.startswith("lib/")}
for name in sorted(LIBRARIES - libraries):
    errors.append(f"{name} is missing")
for name in sorted(libraries - LIBRARIES):
    errors.append(f"{name} is not allowed")

size = os.path.getsize(apk)
if size > MAX_SIZE:
    errors.append(f"the APK has {size} bytes, more than {MAX_SIZE}")

# The versionCode is that of tool/app_version.sh.
tag = os.environ.get("GITHUB_REF_NAME", "")
if tag.startswith("v"):
    major, minor, patch = map(int, tag[1:].split("."))
    for name, value in {
        "versionName": tag[1:],
        "versionCode": str(major * 1_000_000 + minor * 1000 + patch),
    }.items():
        if attribute(manifest, name) != value:
            errors.append(f"android:{name} must be {value} for the tag {tag}")

for error in errors:
    print(error, file=sys.stderr)
sys.exit(1 if errors else 0)
PYTHON
