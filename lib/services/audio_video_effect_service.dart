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
  }) async {
    if (effectId == 'original' || !Platform.isAndroid) return sourcePath;
    final output = await _channel.invokeMethod<String>(
      'processVideoAudio',
      <String, Object>{
        'path': sourcePath,
        'effectId': effectId,
      },
    );
    if (output == null || output.isEmpty || !await File(output).exists()) {
      throw StateError('The Android audio engine did not produce an output video.');
    }
    return output;
  }
}
