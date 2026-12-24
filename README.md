# CamStory

A Flutter story camera starter for Android ARM64 (Android 9–15) and iOS ARM64 (iOS 13+).

## Features
- Live camera preview and front/back camera switching
- Photo capture and video recording with microphone audio
- Optional 3-second photo countdown
- Resolution presets and recording duration indicator
- Four supplied SVG brand-icon concepts in `assets/icons/`

## Requirements
- Flutter 3.24+ / Dart 3.4+
- Android SDK 35 and Java 17 for Android builds
- macOS + Xcode 15+ + CocoaPods for iOS builds

## Setup
```bash
chmod +x setup_camstory.sh
./setup_camstory.sh
flutter pub get
flutter analyze
flutter test
flutter build apk --release --target-platform android-arm64
```

The setup script creates the native Android/iOS scaffolding when absent and applies Android ARM64/API settings. iOS builds must be performed on macOS with Xcode.

## Important MVP note
Captured files are produced by the camera plugin in the app's temporary/cache location. This initial version does not yet publish media into the system gallery. Add a dedicated gallery/media-library workflow before claiming gallery save support.

## Icon concepts
- `camstory-icon-1-bow.svg`: mascot with bow
- `camstory-icon-2-camera.svg`: mascot with camera
- `camstory-icon-3-pro.svg`: Pro mascot
- `camstory-icon-4-ring.svg`: circular badge

## CI build
GitHub Actions checks out the `main` branch explicitly before running analysis, tests, and the ARM64 release APK build.
