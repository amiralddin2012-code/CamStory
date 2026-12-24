import 'dart:math' as math;
import 'dart:typed_data';

import 'audio_effect_catalog.dart';

/// Small PCM16 DSP building block for the future video-audio export pipeline.
///
/// Camera plugin recordings are encoded internally, so this processor is not
/// called by the live camera capture path yet. Decode the audio track to PCM,
/// process it here, then encode/mux it back into the exported video.
class AudioEffectProcessor {
  AudioEffectProcessor._();

  static Int16List process(
    Int16List input, {
    required String effectId,
    required int sampleRate,
    int channels = 1,
  }) {
    if (sampleRate <= 0 || channels <= 0) {
      throw ArgumentError('sampleRate and channels must be positive.');
    }
    final effect = AudioEffectCatalog.byId(effectId);
    final output = Int16List.fromList(input);
    if (effect.id == 'original' || input.isEmpty) return output;

    switch (effect.id) {
      case 'echo':
        _delayMix(input, output, sampleRate, channels,
            delayMilliseconds: 180, wet: 0.32, feedback: 0.12);
        break;
      case 'reverb':
        _delayMix(input, output, sampleRate, channels,
            delayMilliseconds: 42, wet: 0.24, feedback: 0.28);
        break;
      case 'bass':
        _bassBoost(input, output, channels);
        break;
      case 'radio':
        _radio(input, output, channels);
        break;
      case 'vintage':
        _vintage(input, output);
        break;
    }
    return output;
  }

  static void _delayMix(
    Int16List input,
    Int16List output,
    int sampleRate,
    int channels, {
    required int delayMilliseconds,
    required double wet,
    required double feedback,
  }) {
    final delayFrames = math.max(1, sampleRate * delayMilliseconds ~/ 1000).toInt();
    final delaySamples = delayFrames * channels;
    final ring = List<double>.filled(delaySamples, 0);
    for (var i = 0; i < input.length; i++) {
      final delayed = ring[i % delaySamples];
      final dry = input[i].toDouble();
      final mixed = dry + delayed * wet;
      ring[i % delaySamples] = dry + delayed * feedback;
      output[i] = _toPcm16(mixed);
    }
  }

  static void _bassBoost(Int16List input, Int16List output, int channels) {
    final low = List<double>.filled(channels, 0);
    for (var i = 0; i < input.length; i++) {
      final channel = i % channels;
      final sample = input[i].toDouble();
      low[channel] += (sample - low[channel]) * 0.055;
      output[i] = _toPcm16(sample + low[channel] * 0.72);
    }
  }

  static void _radio(Int16List input, Int16List output, int channels) {
    final previous = List<double>.filled(channels, 0);
    for (var i = 0; i < input.length; i++) {
      final channel = i % channels;
      final sample = input[i].toDouble();
      final highPassed = sample - previous[channel] * 0.92;
      previous[channel] = sample;
      output[i] = _toPcm16(_tanh(highPassed / 9000) * 18000);
    }
  }

  static void _vintage(Int16List input, Int16List output) {
    for (var i = 0; i < input.length; i++) {
      output[i] = _toPcm16(_tanh(input[i] / 26000) * 30000);
    }
  }

  static double _tanh(double value) {
    final bounded = value.clamp(-10.0, 10.0).toDouble();
    final exponential = math.exp(2 * bounded);
    return (exponential - 1) / (exponential + 1);
  }

  static int _toPcm16(double value) {
    return value.round().clamp(-32768, 32767).toInt();
  }
}
