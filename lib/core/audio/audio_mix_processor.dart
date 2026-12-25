import 'dart:typed_data';

/// Selects how the background track is combined with captured microphone audio.
enum AudioMixMode { mix, replace }

/// Deterministic PCM16 mixer used by the Android export pipeline.
///
/// Buffers are interleaved PCM16 samples in the same sample rate/channel layout.
/// The background track loops seamlessly by sample frame until [targetSamples]
/// is reached. Processing is bounded by the requested output buffer size.
abstract final class AudioMixProcessor {
  static Int16List process({
    required Int16List? microphone,
    required Int16List music,
    required int targetSamples,
    required int channels,
    required AudioMixMode mode,
    double microphoneGain = 1.0,
    double musicGain = 0.35,
  }) {
    if (channels <= 0) {
      throw ArgumentError.value(channels, 'channels', 'Must be positive.');
    }
    if (targetSamples < 0 || targetSamples % channels != 0) {
      throw ArgumentError.value(
        targetSamples,
        'targetSamples',
        'Must be non-negative and aligned to a complete interleaved frame.',
      );
    }
    if (music.isEmpty || music.length % channels != 0) {
      throw ArgumentError('Music PCM must contain at least one complete frame.');
    }
    if (microphone != null && microphone.length % channels != 0) {
      throw ArgumentError('Microphone PCM must be aligned to complete frames.');
    }
    if (!microphoneGain.isFinite || !musicGain.isFinite ||
        microphoneGain < 0 || musicGain < 0) {
      throw ArgumentError('Audio gains must be finite and non-negative.');
    }

    final output = Int16List(targetSamples);
    final musicFrameCount = music.length ~/ channels;
    final microphoneSamples = microphone;
    for (var frame = 0; frame < targetSamples ~/ channels; frame++) {
      final musicFrameOffset = (frame % musicFrameCount) * channels;
      final microphoneFrameOffset = frame * channels;
      for (var channel = 0; channel < channels; channel++) {
        final musicSample = music[musicFrameOffset + channel] * musicGain;
        var value = musicSample;
        if (mode == AudioMixMode.mix &&
            microphoneSamples != null &&
            microphoneFrameOffset + channel < microphoneSamples.length) {
          value += microphoneSamples[microphoneFrameOffset + channel] *
              microphoneGain;
        }
        output[microphoneFrameOffset + channel] =
            value.round().clamp(-32768, 32767).toInt();
      }
    }
    return output;
  }
}
