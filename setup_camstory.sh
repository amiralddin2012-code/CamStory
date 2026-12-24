#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="${1:-.}"
if [[ "$PROJECT_DIR" != "." ]]; then
  echo "Run this script from the CamStory repository root; custom target copying is not supported." >&2
  exit 2
fi

command -v flutter >/dev/null 2>&1 || {
  echo "Flutter 3.24+ is required and must be available in PATH." >&2
  exit 1
}

echo "Preparing CamStory native scaffolding..."
if [[ ! -d android || ! -d ios ]]; then
  flutter create --org app.camstory --project-name camstory \
    --platforms=android,ios --description "Professional story camera" .
fi

# Keep the requested Android application ID and MainActivity package consistent.
if [[ -f android/app/build.gradle.kts ]]; then
  python3 - <<'PY'
from pathlib import Path
import re
p = Path("android/app/build.gradle.kts")
s = p.read_text()
s = re.sub(r'namespace\\s*=\\s*"[^"]+"', 'namespace = "app.camstory.camera"', s, count=1)
s = re.sub(r'applicationId\\s*=\\s*"[^"]+"', 'applicationId = "app.camstory.camera"', s, count=1)
p.write_text(s)
PY
elif [[ -f android/app/build.gradle ]]; then
  python3 - <<'PY'
from pathlib import Path
import re
p = Path("android/app/build.gradle")
s = p.read_text()
s = re.sub(r"namespace\\s+['\"][^'\"]+['\"]", "namespace 'app.camstory.camera'", s, count=1)
s = re.sub(r"applicationId\\s+['\"][^'\"]+['\"]", "applicationId 'app.camstory.camera'", s, count=1)
p.write_text(s)
PY
fi

if [[ -d android/app/src/main/kotlin ]]; then
  mkdir -p android/app/src/main/kotlin/app/camstory/camera
  cat > android/app/src/main/kotlin/app/camstory/camera/MainActivity.kt <<'KOTLIN'
package app.camstory.camera

import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity()
KOTLIN
  find android/app/src/main/kotlin -name MainActivity.kt ! -path '*/app/camstory/camera/MainActivity.kt' -delete
fi

# Flutter templates differ by version (Groovy vs Kotlin DSL).
if [[ -f android/app/build.gradle.kts ]]; then
  python3 - <<'PY'
from pathlib import Path
p = Path("android/app/build.gradle.kts")
s = p.read_text()
s = s.replace("minSdk = flutter.minSdkVersion", "minSdk = 28")
s = s.replace("targetSdk = flutter.targetSdkVersion", "targetSdk = 35")
if "abiFilters" not in s:
    s = s.replace("versionName = flutter.versionName", "versionName = flutter.versionName\n        ndk { abiFilters += listOf(\"arm64-v8a\") }")
p.write_text(s)
PY
elif [[ -f android/app/build.gradle ]]; then
  python3 - <<'PY'
from pathlib import Path
p = Path("android/app/build.gradle")
s = p.read_text()
s = s.replace("minSdkVersion flutter.minSdkVersion", "minSdkVersion 28")
s = s.replace("targetSdkVersion flutter.targetSdkVersion", "targetSdkVersion 35")
if "abiFilters" not in s:
    s = s.replace("versionName flutterVersionName", "versionName flutterVersionName\n        ndk { abiFilters 'arm64-v8a' }")
p.write_text(s)
PY
fi

mkdir -p android/app/src/main
if [[ -f android/app/src/main/AndroidManifest.xml ]]; then
  python3 - <<'PY'
from pathlib import Path
p = Path("android/app/src/main/AndroidManifest.xml")
s = p.read_text()
permissions = [
'    <uses-permission android:name="android.permission.CAMERA" />',
'    <uses-permission android:name="android.permission.RECORD_AUDIO" />',
]
for item in permissions:
    if item not in s:
        s = s.replace("<manifest ", "<manifest ", 1)
        pos = s.find(">") + 1
        s = s[:pos] + "\n" + item + s[pos:]
p.write_text(s)
PY
fi

# iOS deployment target and privacy descriptions; keep device architecture ARM64.
if [[ -f ios/Runner.xcodeproj/project.pbxproj ]]; then
  python3 - <<'PY'
from pathlib import Path
p = Path("ios/Runner.xcodeproj/project.pbxproj")
s = p.read_text()
import re
s = re.sub(
    r"IPHONEOS_DEPLOYMENT_TARGET = [0-9.]+;",
    "IPHONEOS_DEPLOYMENT_TARGET = 13.0;\\n\\t\\t\\t\\tARCHS = arm64;",
    s,
)
p.write_text(s)
PY
fi

if [[ -f ios/Runner/Info.plist ]]; then
  python3 - <<'PY'
from pathlib import Path
import plistlib
p = Path("ios/Runner/Info.plist")
with p.open("rb") as f:
    data = plistlib.load(f)
data.setdefault("NSCameraUsageDescription", "CamStory needs camera access to capture photos and videos.")
data.setdefault("NSMicrophoneUsageDescription", "CamStory needs microphone access to record video with audio.")
with p.open("wb") as f:
    plistlib.dump(data, f)
PY
fi

echo "Running dependency resolution..."
flutter pub get
echo "CamStory setup completed."
