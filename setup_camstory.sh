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

# Android package identity, SDK levels and ARM64-only output.
# compileSdk 36 is required by the current AndroidX lifecycle dependency
# pulled in by file_picker. targetSdk remains 35 to avoid opting into
# Android 16 runtime behavior until it is explicitly validated.
if [[ -f android/app/build.gradle.kts ]]; then
  python3 - <<'PY'
from pathlib import Path
import re
p = Path("android/app/build.gradle.kts")
s = p.read_text()
s = re.sub(r'namespace\\s*=\\s*"[^"]+"', 'namespace = "app.camstory.camera"', s, count=1)
s = re.sub(r'applicationId\\s*=\\s*"[^"]+"', 'applicationId = "app.camstory.camera"', s, count=1)
s = re.sub(r'compileSdk\\s*=\\s*(?:flutter\\.compileSdkVersion|[0-9]+)', 'compileSdk = 36', s, count=1)
s = re.sub(r'minSdk\\s*=\\s*flutter\\.minSdkVersion', 'minSdk = 28', s)
s = re.sub(r'targetSdk\\s*=\\s*flutter\\.targetSdkVersion', 'targetSdk = 35', s)
s = re.sub(
    r'ndk\\s*\\{[^}]*abiFilters[^}]*\\}',
    'ndk { abiFilters.clear(); abiFilters.add("arm64-v8a") }',
    s,
    count=1,
)
if "abiFilters" not in s:
    s = s.replace(
        "versionName = flutter.versionName",
        'versionName = flutter.versionName\\n        ndk { abiFilters.clear(); abiFilters.add("arm64-v8a") }',
        1,
    )
p.write_text(s)
PY
elif [[ -f android/app/build.gradle ]]; then
  python3 - <<'PY'
from pathlib import Path
import re
p = Path("android/app/build.gradle")
s = p.read_text()
s = re.sub(r"namespace\\s+['\\"][^'\\"]+['\\"]", "namespace 'app.camstory.camera'", s, count=1)
s = re.sub(r"applicationId\\s+['\\"][^'\\"]+['\\"]", "applicationId 'app.camstory.camera'", s, count=1)
s = re.sub(r"compileSdkVersion\\s+(?:flutter\\.compileSdkVersion|[0-9]+)", "compileSdkVersion 36", s, count=1)
s = re.sub(r"minSdkVersion\\s+flutter\\.minSdkVersion", "minSdkVersion 28", s)
s = re.sub(r"targetSdkVersion\\s+flutter\\.targetSdkVersion", "targetSdkVersion 35", s)
s = re.sub(
    r'ndk\\s*\\{[^}]*abiFilters[^}]*\\}',
    "ndk { abiFilters.clear(); abiFilters.add('arm64-v8a') }",
    s,
    count=1,
)
if "abiFilters" not in s:
    s = s.replace(
        "versionName flutterVersionName",
        "versionName flutterVersionName\\n        ndk { abiFilters 'arm64-v8a' }",
        1,
    )
p.write_text(s)
PY
fi


# Ensure the CI release APK is signed and installable. This deliberately uses
# the generated Android debug certificate for CI/test distribution only.
# Production publishing must use a persistent private release keystore.
if [[ -f android/app/build.gradle.kts ]]; then
  python3 - <<'PY'
from pathlib import Path
import re
p = Path("android/app/build.gradle.kts")
s = p.read_text()
needle = 'signingConfig = signingConfigs.getByName("debug")'
if needle not in s:
    match = re.search(r'(\\brelease\\s*\\{)', s)
    if not match:
        raise SystemExit("Could not locate Android release build type for signing.")
    s = s[:match.end()] + "\\n            " + needle + s[match.end():]
p.write_text(s)
PY
elif [[ -f android/app/build.gradle ]]; then
  python3 - <<'PY'
from pathlib import Path
import re
p = Path("android/app/build.gradle")
s = p.read_text()
needle = "signingConfig signingConfigs.debug"
if needle not in s:
    match = re.search(r'(\\brelease\\s*\\{)', s)
    if not match:
        raise SystemExit("Could not locate Android release build type for signing.")
    s = s[:match.end()] + "\\n            " + needle + s[match.end():]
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
  cp native/android/MainActivity.kt android/app/src/main/kotlin/app/camstory/camera/MainActivity.kt
  cp native/android/AudioVideoProcessor.kt android/app/src/main/kotlin/app/camstory/camera/AudioVideoProcessor.kt
fi

# Camera and microphone permissions; both hardware features remain optional.
if [[ -f android/app/src/main/AndroidManifest.xml ]]; then
  python3 - <<'PY'
from pathlib import Path
import re
p = Path("android/app/src/main/AndroidManifest.xml")
s = p.read_text()
s = re.sub(r'android:label="[^"]+"', 'android:label="CamStory"', s, count=1)
if 'android:label=' not in s:
    s = s.replace('<application', '<application android:label="CamStory"', 1)
for permission in (
    '    <uses-permission android:name="android.permission.CAMERA" />',
    '    <uses-permission android:name="android.permission.RECORD_AUDIO" />',
):
    if permission not in s:
        s = s.replace("<application", permission + "\\n    <application", 1)
for feature in (
    '    <uses-feature android:name="android.hardware.camera.any" android:required="false" />',
    '    <uses-feature android:name="android.hardware.microphone" android:required="false" />',
):
    if feature not in s:
        marker = '    <uses-permission android:name="android.permission.RECORD_AUDIO" />'
        s = s.replace(marker, marker + "\\n" + feature, 1)
p.write_text(s)
PY
fi


# The LiteRT multiclass segmentation plugin requires iOS 15+.
if [[ -f ios/Podfile ]]; then
  sed -i -E "s/platform :ios, '[0-9.]+/platform :ios, '15.5/" ios/Podfile
fi

# iOS camera/microphone purpose strings and ARM64 deployment target.
if [[ -f ios/Runner.xcodeproj/project.pbxproj ]]; then
  python3 - <<'PY'
from pathlib import Path
import re
p = Path("ios/Runner.xcodeproj/project.pbxproj")
s = p.read_text()
s = re.sub(r"IPHONEOS_DEPLOYMENT_TARGET = [0-9.]+;", "IPHONEOS_DEPLOYMENT_TARGET = 15.5;", s)
if "ARCHS = arm64;" not in s:
    s = s.replace("IPHONEOS_DEPLOYMENT_TARGET = 15.5;", "IPHONEOS_DEPLOYMENT_TARGET = 15.5;\\n\\t\\t\\t\\tARCHS = arm64;")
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

# Generate a native adaptive launcher icon for Android 8+ (including Android 9+).
if [[ -f android/app/src/main/AndroidManifest.xml ]]; then
  mkdir -p android/app/src/main/res/drawable android/app/src/main/res/mipmap-anydpi-v26 android/app/src/main/res/values
  cat > android/app/src/main/res/drawable/ic_camstory_foreground.xml <<'XML'
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="108dp" android:height="108dp"
    android:viewportWidth="108" android:viewportHeight="108">
    <path android:fillColor="#FFFFFFFF"
        android:pathData="M30,34 L41,34 L47,27 L63,27 L69,34 L78,34 C84,34 88,38 88,44 L88,70 C88,76 84,80 78,80 L30,80 C24,80 20,76 20,70 L20,44 C20,38 24,34 30,34 Z"/>
    <path android:fillColor="#FF17142B"
        android:pathData="M54,39 A17,17 0,1 0,54 73 A17,17 0,1 0,54 39 Z"/>
    <path android:fillColor="#FF9B7BFF"
        android:pathData="M54,44 A12,12 0,1 0,54 68 A12,12 0,1 0,54 44 Z"/>
    <path android:fillColor="#FFFFFFFF"
        android:pathData="M76,40 A3,3 0,1 0,76 46 A3,3 0,1 0,76 40 Z"/>
    <path android:fillColor="#FFFFFFFF"
        android:pathData="M54,48 A8,8 0,1 0,54 64 A8,8 0,1 0,54 48 Z"/>
</vector>
XML
  cat > android/app/src/main/res/values/ic_camstory_colors.xml <<'XML'
<resources>
    <color name="ic_camstory_background">#10111B</color>
</resources>
XML
  cat > android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml <<'XML'
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_camstory_background" />
    <foreground android:drawable="@drawable/ic_camstory_foreground" />
</adaptive-icon>
XML
  python3 - <<'PY'
from pathlib import Path
p = Path("android/app/src/main/AndroidManifest.xml")
s = p.read_text()
if 'android:icon=' not in s:
    s = s.replace('<application', '<application android:icon="@mipmap/ic_launcher"', 1)
if 'android:roundIcon=' not in s:
    s = s.replace('android:icon="@mipmap/ic_launcher"', 'android:icon="@mipmap/ic_launcher" android:roundIcon="@mipmap/ic_launcher"', 1)
p.write_text(s)
PY
fi

echo "Resolving Flutter dependencies..."
flutter pub get
# Bundle Apache-2.0 face detection, face mesh, iris and multiclass skin models.
echo "Bundling CamStory face and skin models..."
dart run face_detection_tflite:download_models --models selfie_multiclass.tflite,face_detection_back.tflite,face_detection_front.tflite,face_landmark.tflite,iris_landmark.tflite,face_blendshapes.tflite
echo "CamStory setup completed."
