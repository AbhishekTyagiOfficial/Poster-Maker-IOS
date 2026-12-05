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

flutter pub get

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

# 2. Enforce iOS deployment target 13.0 in Podfile (when CocoaPods is used) and Xcode project
podfile = root / "ios" / "Podfile"
if podfile.exists():
    pod_txt = podfile.read_text(encoding="utf-8")
    pod_txt, pod_subs = re.subn(
        r"^#?\s*platform\s*:ios,\s*'[^']+'",
        "platform :ios, '13.0'",
        pod_txt,
        flags=re.MULTILINE,
    )
    if pod_subs == 0 and "platform :ios, '13.0'" not in pod_txt:
        pod_txt = "platform :ios, '13.0'\n" + pod_txt
    podfile.write_text(pod_txt, encoding="utf-8")
    if "platform :ios, '13.0'" not in pod_txt:
        raise RuntimeError("Failed to set iOS 13.0 in Podfile")
else:
    print("Info: ios/Podfile not present (Swift Package Manager active); skipping Podfile patch.")

pbxproj = root / "ios" / "Runner.xcodeproj" / "project.pbxproj"
if not pbxproj.exists():
    raise RuntimeError("ios/Runner.xcodeproj/project.pbxproj missing")
pbx_txt = pbxproj.read_text(encoding="utf-8")
pbx_txt = re.sub(
    r"IPHONEOS_DEPLOYMENT_TARGET\s*=\s*[0-9]+(?:\.[0-9]+)?;",
    "IPHONEOS_DEPLOYMENT_TARGET = 13.0;",
    pbx_txt,
)
pbx_txt = re.sub(
    r"PRODUCT_BUNDLE_IDENTIFIER\s*=\s*com\.elitestrikers\.squadPosterFlutter\.RunnerTests;",
    "PRODUCT_BUNDLE_IDENTIFIER = com.elitestrikers.squadposter.RunnerTests;",
    pbx_txt,
    flags=re.IGNORECASE,
)
pbx_txt = re.sub(
    r"PRODUCT_BUNDLE_IDENTIFIER\s*=\s*com\.elitestrikers\.squadPosterFlutter;",
    "PRODUCT_BUNDLE_IDENTIFIER = com.elitestrikers.squadposter;",
    pbx_txt,
    flags=re.IGNORECASE,
)
pbxproj.write_text(pbx_txt, encoding="utf-8")
if "IPHONEOS_DEPLOYMENT_TARGET = 13.0;" not in pbx_txt:
    raise RuntimeError("Failed to set IPHONEOS_DEPLOYMENT_TARGET = 13.0")
if "PRODUCT_BUNDLE_IDENTIFIER = com.elitestrikers.squadposter;" not in pbx_txt:
    raise RuntimeError("Failed to set PRODUCT_BUNDLE_IDENTIFIER = com.elitestrikers.squadposter")

# 3. Set distinct Android applicationId and ensure minSdk >= 24 (required by gal)
gradle_patched = False
for gradle_rel in ("android/app/build.gradle.kts", "android/app/build.gradle"):
    gradle_path = root / gradle_rel
    if not gradle_path.exists():
        continue
    txt = gradle_path.read_text(encoding="utf-8")
    txt = re.sub(
        r'applicationId(\s*=?\s*)"[^"]+"',
        r'applicationId\1"com.elitestrikers.squadposter.flutter"',
        txt,
    )
    txt = re.sub(
        r"minSdk(\s*=?\s*)(?:flutter\.minSdkVersion|[0-9]+)",
        r"minSdk\g<1>24",
        txt,
    )
    txt = re.sub(
        r"minSdkVersion(\s*=?\s*)(?:flutter\.minSdkVersion|[0-9]+)",
        r"minSdkVersion\g<1>24",
        txt,
    )
    gradle_path.write_text(txt, encoding="utf-8")
    if '"com.elitestrikers.squadposter.flutter"' not in txt:
        raise RuntimeError(f"Failed to set Android applicationId in {gradle_rel}")
    if not re.search(r"(?:minSdk|minSdkVersion)\s*=?\s*24", txt):
        raise RuntimeError(f"Failed to set Android minSdk 24 in {gradle_rel}")
    gradle_patched = True

if not gradle_patched:
    raise RuntimeError("No Android build.gradle(.kts) found")
PY

cp "$ROOT_DIR/overrides/android/AndroidManifest.xml" "$ROOT_DIR/android/app/src/main/AndroidManifest.xml"

dart run flutter_launcher_icons
