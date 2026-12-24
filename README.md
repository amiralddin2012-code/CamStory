# CamStory Pro

A Flutter camera app foundation for Android ARM64 (Android 9–15) and iOS ARM64 (iOS 13+).

## Implemented in this milestone

- Live camera preview and front/back camera switching.
- Photo capture and video recording with microphone audio.
- Configurable photo countdown: Off, 3, 5 or 10 seconds.
- Tap the countdown overlay to cancel an active countdown.
- Resolution presets and recording duration indicator.
- Persistent in-app media library stored in the application's documents directory.
- Gallery grid for captured photos and videos, with long-press deletion.
- Photo review with zoom.
- Persistent countdown preference.

## Explicit limitations

- The in-app library is private to CamStory. Media is **not yet exported to the public Android/iOS system gallery**.
- The current video review screen identifies saved video files but does not play them.
- Preview color/beauty/face tracking, AR masks, audio effects and rendered video export are not implemented by this milestone. They require real processing backends; model classes or placeholder methods alone do not provide those features.
- The app does not claim that preview-only filters are baked into captured media.

## Requirements

- Flutter 3.24+ / Dart 3.4+
- Android SDK 35 and Java 21 for CI builds.
- macOS + Xcode + CocoaPods for iOS builds.

## Setup

```bash
chmod +x setup_camstory.sh
./setup_camstory.sh
flutter pub get
flutter analyze
flutter test
flutter build apk --release --target-platform android-arm64
```

The setup script creates native Android/iOS scaffolding when absent and applies Android ARM64/API settings. iOS builds must be performed on macOS with Xcode.

## CI

GitHub Actions runs dependency resolution, static analysis, tests and an Android ARM64 release APK build. The APK is uploaded as a workflow artifact.
