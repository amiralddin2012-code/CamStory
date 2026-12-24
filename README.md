# CamStory Pro

A Flutter camera application targeting Android ARM64 (Android 9–15) and iOS ARM64 (iOS 13+).

## Current implementation

- Live camera preview and front/back camera switching
- Photo capture and video recording with microphone audio
- Countdown settings and cancellation
- Resolution presets and recording duration indicator
- App-private media library, gallery and media review flows
- Persistent user settings
- Hive bootstrap for local feature data
- SVG brand icon concepts in `assets/icons/`

This repository is a camera and private-media foundation. Real-time face tracking, AR masks, beauty processing, LUT rendering, audio effects, and rendered video post-processing require their own production engines and are not claimed as implemented by merely including data models or dependencies.

## Platform requirements

- Flutter 3.24+ / Dart 3.4+
- Android 9+ (minSdk 28), target API 35, ARM64 only
- Java 21 for the Android CI build
- iOS 13+, ARM64; iOS compilation requires macOS, Xcode and CocoaPods

## Dependencies

- `camera`, `camera_android_camerax`, `camera_avfoundation`: native camera implementations
- `flutter_riverpod`: application state management
- `hive`, `hive_flutter`: local key-value storage
- `shared_preferences`: persistent lightweight settings
- `path_provider`: app-private filesystem paths
- `permission_handler`: runtime permissions
- `google_fonts`: typography
- `image`: image processing primitives
- `collection`: collection utilities

## Setup

```bash
chmod +x setup_camstory.sh
./setup_camstory.sh
flutter analyze --no-fatal-infos
flutter test
flutter build apk --release --target-platform android-arm64
```

The setup script creates native Android/iOS scaffolding if absent and configures the Android application ID, Android API levels, ARM64 ABI, camera/microphone permissions, and iOS deployment target and privacy descriptions.

## Media storage note

The private media library stores media inside the application's own storage. Publishing media into the public system gallery is a separate capability and must be implemented and tested before it is advertised as available.

## CI

GitHub Actions resolves dependencies, runs analysis and tests, builds an Android ARM64 release APK, and uploads the APK as a workflow artifact. iOS builds must be performed on macOS with Xcode.
