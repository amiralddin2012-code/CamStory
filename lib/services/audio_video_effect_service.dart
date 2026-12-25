import 'dart:io';

import 'package:flutter/services.dart';

/// Bridges recorded MP4 audio to the Android MediaCodec DSP + MediaMuxer path.
/// iOS keeps the original audio track until its AVFoundation implementation
/// is added; no unsupported processing is silently claimed there.
abstract final class AudioVideoEffectService {
  static const MethodChannel _channel = MethodChannel('camstory/audio_effects');

  static Future<String> process(
    String sourcePath, {
    required String effectId,
    String? musicPath,
    String musicMode = 'mix',
    double microphoneGain = 1.0,
    double musicGain = 0.35,
  }) async {
    if ((effectId == 'original' && (musicPath == null || musicPath.isEmpty)) ||
        !Platform.isAndroid) {
      if (musicPath != null && musicPath.isNotEmpty && !Platform.isAndroid) {
        throw UnsupportedError('Background music export is currently supported on Android only.');
      }
      return sourcePath;
    }
    final output = await _channel.invokeMethod<String>(
      'processVideoAudio',
      <String, Object?>{
        'path': sourcePath,
        'effectId': effectId,
        'musicPath': musicPath,
        'musicMode': musicMode,
        'microphoneGain': microphoneGain,
        'musicGain': musicGain,
      },
    );
    if (output == null || output.isEmpty || !await File(output).exists()) {
      throw StateError('The Android audio engine did not produce an output video.');
    }
    return output;
  }
}
