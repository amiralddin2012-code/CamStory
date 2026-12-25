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
      case 'chorus':
        _chorus(input, output, sampleRate, channels);
        break;
      case 'telephone':
        _telephone(input, output, sampleRate, channels);
        break;
      case 'robot':
        _robot(input, output, sampleRate, channels);
        break;
      case 'distortion':
        _distortion(input, output);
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

  static void _chorus(
    Int16List input,
    Int16List output,
    int sampleRate,
    int channels,
  ) {
    final maxDelayFrames = math.max(2, sampleRate * 35 ~/ 1000).toInt();
    final ring = List<double>.filled(maxDelayFrames * channels, 0);
    var writeIndex = 0;
    for (var i = 0; i < input.length; i++) {
      final frame = i ~/ channels;
      final lfo = (math.sin(2 * math.pi * frame / (sampleRate * 0.7)) + 1) / 2;
      final delayFrames = (sampleRate * (0.012 + 0.016 * lfo))
          .round()
          .clamp(1, maxDelayFrames - 1)
          .toInt();
      final delaySamples = delayFrames * channels;
      final readIndex = (writeIndex - delaySamples + ring.length) % ring.length;
      final dry = input[i].toDouble();
      final delayed = ring[readIndex];
      ring[writeIndex] = dry;
      output[i] = _toPcm16(dry * 0.78 + delayed * 0.42);
      writeIndex = (writeIndex + 1) % ring.length;
    }
  }

  static void _telephone(
    Int16List input,
    Int16List output,
    int sampleRate,
    int channels,
  ) {
    final previousInput = List<double>.filled(channels, 0);
    final lowPass = List<double>.filled(channels, 0);
    final highPassAlpha = math.exp(-2 * math.pi * 280 / sampleRate);
    final lowPassAlpha = 1 - math.exp(-2 * math.pi * 3400 / sampleRate);
    for (var i = 0; i < input.length; i++) {
      final channel = i % channels;
      final sample = input[i].toDouble();
      final high = highPassAlpha * (lowPass[channel] + sample - previousInput[channel]);
      previousInput[channel] = sample;
      lowPass[channel] += (high - lowPass[channel]) * lowPassAlpha;
      output[i] = _toPcm16(_tanh(lowPass[channel] / 15000) * 24500);
    }
  }

  static void _robot(
    Int16List input,
    Int16List output,
    int sampleRate,
    int channels,
  ) {
    for (var i = 0; i < input.length; i++) {
      final frame = i ~/ channels;
      final carrier = math.sin(2 * math.pi * 42 * frame / sampleRate);
      output[i] = _toPcm16(input[i] * carrier * 1.65);
    }
  }

  static void _distortion(Int16List input, Int16List output) {
    for (var i = 0; i < input.length; i++) {
      output[i] = _toPcm16(_tanh(input[i] / 8500) * 28500);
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
