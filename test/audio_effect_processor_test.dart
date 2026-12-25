import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:camstory/core/audio/audio_effect_catalog.dart';
import 'package:camstory/core/audio/audio_effect_processor.dart';
import 'package:camstory/core/audio/audio_mix_processor.dart';

void main() {
  group('AudioEffectCatalog', () {
    test('contains the neutral and creative sound presets', () {
      expect(AudioEffectCatalog.values.map((e) => e.id), containsAll([
        'original', 'echo', 'reverb', 'bass', 'radio', 'vintage',
        'chorus', 'telephone', 'robot', 'distortion',
      ]));
    });

    test('unknown preset safely falls back to original', () {
      expect(AudioEffectCatalog.byId('missing').id, 'original');
    });
  });

  group('AudioEffectProcessor', () {
    final source = Int16List.fromList(
      List<int>.generate(24000, (i) => i % 2 == 0 ? 12000 : -12000),
    );

    test('original preset preserves PCM samples', () {
      final result = AudioEffectProcessor.process(
        source, effectId: 'original', sampleRate: 48000,
      );
      expect(result, orderedEquals(source));
      expect(identical(result, source), isFalse);
    });

    test('creative presets return valid PCM16 samples', () {
      for (final preset in AudioEffectCatalog.values.skip(1)) {
        final result = AudioEffectProcessor.process(
          source, effectId: preset.id, sampleRate: 48000, channels: 2,
        );
        expect(result.length, source.length);
        expect(result.every((sample) => sample >= -32768 && sample <= 32767), isTrue);
      }
    });

    test('rejects invalid PCM format parameters', () {
      expect(
        () => AudioEffectProcessor.process(
          source, effectId: 'echo', sampleRate: 0,
        ),
        throwsArgumentError,
      );
    });

    test('handles empty audio buffers', () {
      expect(
        AudioEffectProcessor.process(
          Int16List(0), effectId: 'echo', sampleRate: 48000,
        ),
        isEmpty,
      );
    });
  });

  group('AudioMixProcessor', () {
    test('mixes microphone and music with independent gains', () {
      final result = AudioMixProcessor.process(
        microphone: Int16List.fromList([10000, -10000, 20000, -20000]),
        music: Int16List.fromList([4000, 4000]),
        targetSamples: 4,
        channels: 2,
        mode: AudioMixMode.mix,
        microphoneGain: 0.5,
        musicGain: 0.25,
      );
      expect(result, orderedEquals([6000, -4000, 11000, -9000]));
    });

    test('replace mode excludes microphone and repeats music to target length', () {
      final result = AudioMixProcessor.process(
        microphone: Int16List.fromList([30000, 30000, 30000, 30000]),
        music: Int16List.fromList([1000, -1000]),
        targetSamples: 8,
        channels: 2,
        mode: AudioMixMode.replace,
        microphoneGain: 1,
        musicGain: 0.5,
      );
      expect(result, orderedEquals([500, -500, 500, -500, 500, -500, 500, -500]));
    });

    test('mix mode pads missing microphone tail with background music', () {
      final result = AudioMixProcessor.process(
        microphone: Int16List.fromList([1000, 1000]),
        music: Int16List.fromList([2000, 2000]),
        targetSamples: 4,
        channels: 2,
        mode: AudioMixMode.mix,
        microphoneGain: 1.0,
        musicGain: 1.0,
      );
      expect(result, orderedEquals([3000, 3000, 2000, 2000]));
    });

    test('saturates output without overflowing PCM16', () {
      final result = AudioMixProcessor.process(
        microphone: Int16List.fromList([30000]),
        music: Int16List.fromList([30000]),
        targetSamples: 1,
        channels: 1,
        mode: AudioMixMode.mix,
      );
      expect(result.single, 32767);
    });

    test('rejects invalid frame alignment and empty music', () {
      expect(
        () => AudioMixProcessor.process(
          microphone: null,
          music: Int16List.fromList([1, 2]),
          targetSamples: 3,
          channels: 2,
          mode: AudioMixMode.replace,
        ),
        throwsArgumentError,
      );
      expect(
        () => AudioMixProcessor.process(
          microphone: null,
          music: Int16List(0),
          targetSamples: 2,
          channels: 1,
          mode: AudioMixMode.replace,
        ),
        throwsArgumentError,
      );
    });
  });

}
