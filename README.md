# CamStory

Flutter camera application targeting Android ARM64 (Android 9–15) and iOS ARM64 (iOS 13+).

## Current implementation

- Live camera preview and front/back camera switching
- Photo capture and video recording with microphone audio
- Three-second photo countdown
- Resolution presets and recording duration indicator
- Four supplied SVG brand-icon concepts in `assets/icons/`
- Hive initialization helper for local app data

This repository is an application foundation. Advanced face tracking, real-time AR masks, beauty processing, LUT rendering, audio effects, and final video post-processing are not considered implemented until their processing engines and user-facing flows are integrated and tested.

## Runtime and build requirements

- Flutter 3.24+ / Dart 3.4+
- Android: minSdk 28 (Android 9), targetSdk 35, ARM64 only
- Java 21 for the Android CI build
- iOS: deployment target 13.0, ARM64; build requires macOS, Xcode and CocoaPods

## Main dependencies

- `camera` and `camera_android_camerax`: camera preview, capture and recording
- `flutter_riverpod`: application state management
- `hive` and `hive_flutter`: local key-value persistence
- `path_provider`: application storage paths
- `permission_handler`: runtime camera and microphone permissions
- `google_fonts`: typography
- `image`: image processing primitives
- `collection`: collection utilities

The iOS camera implementation is supplied by the federated camera plugin when resolving the package graph; it does not need a separate direct dependency for this app.

## Setup

```bash
chmod +x setup_camstory.sh
./setup_camstory.sh
flutter analyze --no-fatal-infos
flutter test
flutter build apk --release --target-platform android-arm64
```

The setup script creates native Android/iOS scaffolding if it is missing, then configures the Android package ID, API levels, ARM64 ABI, camera/microphone permissions, and iOS camera/microphone usage descriptions.

## Media storage note

The camera plugin initially returns media in its app-controlled temporary/cache location. This foundation does not yet publish captured media into the system gallery. A gallery/media-library workflow is required before claiming gallery-save support.

## CI

GitHub Actions resolves dependencies, runs static analysis and tests, builds an Android ARM64 release APK, and uploads the APK as a workflow artifact. iOS builds must be performed on macOS with Xcode.
