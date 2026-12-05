#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

if [ ! -d "$ROOT_DIR/ios" ] || [ ! -d "$ROOT_DIR/android" ]; then
  TMP_SCAFFOLD="$(mktemp -d)"
  trap 'rm -rf "$TMP_SCAFFOLD"' EXIT

  flutter create \
    --org com.elitestrikers \
    --project-name squad_poster_flutter \
    --platforms=ios,android \
    "$TMP_SCAFFOLD"

  if [ ! -d "$ROOT_DIR/ios" ]; then
    cp -R "$TMP_SCAFFOLD/ios" "$ROOT_DIR/ios"
  fi
  if [ ! -d "$ROOT_DIR/android" ]; then
    cp -R "$TMP_SCAFFOLD/android" "$ROOT_DIR/android"
  fi
fi

python3 - "$ROOT_DIR" <<'PY'
import json
import pathlib
import plistlib
import re
import sys

root = pathlib.Path(sys.argv[1])

# 1. Merge iOS Info.plist keys without clobbering Flutter template keys
plist_path = root / "ios" / "Runner" / "Info.plist"
overrides_path = root / "overrides" / "ios" / "info_plist_overrides.json"
with plist_path.open("rb") as f:
    plist_data = plistlib.load(f)
overrides = json.loads(overrides_path.read_text(encoding="utf-8"))
plist_data.update(overrides)
with plist_path.open("wb") as f:
    plistlib.dump(plist_data, f)

# 2. Enforce iOS deployment target 13.0 in Podfile and Xcode project
podfile = root / "ios" / "Podfile"
if podfile.exists():
    txt = podfile.read_text(encoding="utf-8")
    txt = re.sub(
        r"^#?\s*platform\s*:ios,\s*'[^']+'",
        "platform :ios, '13.0'",
        txt,
        flags=re.MULTILINE,
    )
    podfile.write_text(txt, encoding="utf-8")

pbxproj = root / "ios" / "Runner.xcodeproj" / "project.pbxproj"
if pbxproj.exists():
    txt = pbxproj.read_text(encoding="utf-8")
    txt = re.sub(
        r"IPHONEOS_DEPLOYMENT_TARGET\s*=\s*[0-9]+\.[0-9]+;",
        "IPHONEOS_DEPLOYMENT_TARGET = 13.0;",
        txt,
    )
    txt = re.sub(
        r"PRODUCT_BUNDLE_IDENTIFIER\s*=\s*com\.elitestrikers\.squadPosterFlutter\.RunnerTests;",
        "PRODUCT_BUNDLE_IDENTIFIER = com.elitestrikers.squadposter.RunnerTests;",
        txt,
    )
    txt = re.sub(
        r"PRODUCT_BUNDLE_IDENTIFIER\s*=\s*com\.elitestrikers\.squadPosterFlutter;",
        "PRODUCT_BUNDLE_IDENTIFIER = com.elitestrikers.squadposter;",
        txt,
    )
    pbxproj.write_text(txt, encoding="utf-8")

# 3. Set distinct Android applicationId to avoid conflicts with existing APK installs
for gradle_rel in ("android/app/build.gradle.kts", "android/app/build.gradle"):
    gradle_path = root / gradle_rel
    if gradle_path.exists():
        txt = gradle_path.read_text(encoding="utf-8")
        txt = re.sub(
            r'applicationId(\s*=?\s*)"[^"]+"',
            r'applicationId\1"com.elitestrikers.squadposter.flutter"',
            txt,
        )
        gradle_path.write_text(txt, encoding="utf-8")
PY

cp "$ROOT_DIR/overrides/android/AndroidManifest.xml" "$ROOT_DIR/android/app/src/main/AndroidManifest.xml"

flutter pub get
dart run flutter_launcher_icons
