#!/usr/bin/env bash
set -euo pipefail

# Run from the repository root; the script intentionally operates on the
# current checkout and never copies files into an arbitrary destination.
ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
cd "$ROOT"

command -v flutter >/dev/null 2>&1 || {
  echo "Flutter 3.24+ is required and must be available in PATH." >&2
  exit 1
}
command -v python3 >/dev/null 2>&1 || {
  echo "Python 3 is required to configure native project files." >&2
  exit 1
}

echo "Preparing CamStory native scaffolding..."
if [[ ! -d android || ! -d ios ]]; then
  flutter create --org app.camstory --project-name camstory \
    --platforms=android,ios --description "Professional story camera" .
fi

# Android package identity, minimum/target SDK and ARM64-only output.
if [[ -f android/app/build.gradle.kts ]]; then
  python3 - <<'PY'
from pathlib import Path
import re
p = Path("android/app/build.gradle.kts")
s = p.read_text()
s = re.sub(r'namespace\s*=\s*"[^"]+"', 'namespace = "app.camstory.camera"', s, count=1)
s = re.sub(r'applicationId\s*=\s*"[^"]+"', 'applicationId = "app.camstory.camera"', s, count=1)
s = re.sub(r'minSdk\s*=\s*flutter\.minSdkVersion', 'minSdk = 28', s)
s = re.sub(r'targetSdk\s*=\s*flutter\.targetSdkVersion', 'targetSdk = 35', s)
if "abiFilters" not in s:
    s = s.replace("versionName = flutter.versionName", 'versionName = flutter.versionName\n        ndk { abiFilters += listOf("arm64-v8a") }')
p.write_text(s)
PY
elif [[ -f android/app/build.gradle ]]; then
  python3 - <<'PY'
from pathlib import Path
import re
p = Path("android/app/build.gradle")
s = p.read_text()
s = re.sub(r"namespace\s+['\"][^'\"]+['\"]", "namespace 'app.camstory.camera'", s, count=1)
s = re.sub(r"applicationId\s+['\"][^'\"]+['\"]", "applicationId 'app.camstory.camera'", s, count=1)
s = re.sub(r"minSdkVersion\s+flutter\.minSdkVersion", "minSdkVersion 28", s)
s = re.sub(r"targetSdkVersion\s+flutter\.targetSdkVersion", "targetSdkVersion 35", s)
if "abiFilters" not in s:
    s = s.replace("versionName flutterVersionName", "versionName flutterVersionName\n        ndk { abiFilters 'arm64-v8a' }")
p.write_text(s)
PY
fi

# Keep MainActivity package aligned with the application ID.
if [[ -d android/app/src/main/kotlin ]]; then
  mkdir -p android/app/src/main/kotlin/app/camstory/camera
  cat > android/app/src/main/kotlin/app/camstory/camera/MainActivity.kt <<'KOTLIN'
package app.camstory.camera

import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity()
KOTLIN
  find android/app/src/main/kotlin -name MainActivity.kt ! -path '*/app/camstory/camera/MainActivity.kt' -delete
fi

# Camera and microphone permissions; both hardware features remain optional.
if [[ -f android/app/src/main/AndroidManifest.xml ]]; then
  python3 - <<'PY'
from pathlib import Path
p = Path("android/app/src/main/AndroidManifest.xml")
s = p.read_text()
for permission in (
    '    <uses-permission android:name="android.permission.CAMERA" />',
    '    <uses-permission android:name="android.permission.RECORD_AUDIO" />',
):
    if permission not in s:
        s = s.replace("<application", permission + "\n    <application", 1)
for feature in (
    '    <uses-feature android:name="android.hardware.camera.any" android:required="false" />',
    '    <uses-feature android:name="android.hardware.microphone" android:required="false" />',
):
    if feature not in s:
        marker = '    <uses-permission android:name="android.permission.RECORD_AUDIO" />'
        s = s.replace(marker, marker + "\n" + feature, 1)
p.write_text(s)
PY
fi

# iOS camera/microphone purpose strings and ARM64 deployment target.
if [[ -f ios/Runner.xcodeproj/project.pbxproj ]]; then
  python3 - <<'PY'
from pathlib import Path
import re
p = Path("ios/Runner.xcodeproj/project.pbxproj")
s = p.read_text()
s = re.sub(r"IPHONEOS_DEPLOYMENT_TARGET = [0-9.]+;", "IPHONEOS_DEPLOYMENT_TARGET = 13.0;", s)
if "ARCHS = arm64;" not in s:
    s = s.replace("IPHONEOS_DEPLOYMENT_TARGET = 13.0;", "IPHONEOS_DEPLOYMENT_TARGET = 13.0;\n\t\t\t\tARCHS = arm64;")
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

echo "Resolving Flutter dependencies..."
flutter pub get
echo "CamStory setup completed."
