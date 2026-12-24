# CamStory Pro

A Flutter camera application targeting Android ARM64 (Android 9–15) and iOS (iOS 13+).

## Implemented foundation

- Live camera preview, front/back switching and resolution presets
- Photo capture and video recording with microphone audio
- Countdown capture and recording lifecycle handling
- Private app media library with saved captures, browsing, review and deletion
- Local Hive initialization and SharedPreferences dependency for settings
- Five selectable live color looks (Natural, Golden, Cool, Mono, Vintage)
- Four story-frame templates (Clean, Memory, Story, Neon)
- Animated template text and a reusable overlay widget
- Local video playback in the review player
- Audio preview service for a supplied local audio file
- Camera and microphone permission handling
- SVG brand icon concepts in `assets/icons/`

## Important effect pipeline boundaries

The color looks and story frames are currently applied to the **live Flutter preview layer**. The camera plugin records the camera stream independently, so these overlays are not yet composited into the saved photo/video files. The audio service previews a supplied audio file; it does not yet mix sound effects into recordings or alter microphone pitch. Face tracking, face-aware beauty, AR masks, LUT export, and a production video-rendering pipeline are not yet implemented.

This distinction is intentional: a preview overlay is not advertised as a rendered media effect. The next engine stages need a frame-processing path for photos, a GPU/native recording compositor for video, a face-landmark runtime, and a supported audio post-processing pipeline.

## Dependencies

- `camera`, `camera_android_camerax`: camera capture and recording
- `flutter_riverpod`: application state management
- `hive`, `hive_flutter`: local database bootstrap
- `shared_preferences`: persistent lightweight settings
- `path_provider`: private media storage
- `permission_handler`: runtime permissions
- `image`: image-processing primitives for future export pipeline
- `flutter_animate`: animated template UI
- `google_fonts`: typography support
- `just_audio`, `audio_session`: local audio preview
- `video_player`: local video review
- `collection`: collection utilities

## Platform requirements

- Flutter 3.24+ / Dart 3.4+
- Android 9+ (minSdk 28), target API 35, ARM64 only
- Java 21 for Android CI
- iOS 13+; iOS compilation requires macOS, Xcode and CocoaPods

## Setup and build

```bash
chmod +x setup_camstory.sh
./setup_camstory.sh
flutter analyze --no-fatal-infos
flutter test
flutter build apk --release --target-platform android-arm64
```

The setup script creates native Android/iOS scaffolding if missing, then configures the Android application ID, SDK levels, ARM64 ABI, camera/microphone permissions, iOS deployment target and privacy descriptions.

## Storage

Captured media is copied into the app's private documents directory under `CamStory/media`. It is not yet published to the public Android/iOS system gallery. Removing the app will normally remove this private media unless the user exports it first.

## CI

GitHub Actions runs dependency resolution, static analysis, tests and an Android ARM64 release build. The generated APK is uploaded as a workflow artifact when the build succeeds. iOS builds require macOS with Xcode.
