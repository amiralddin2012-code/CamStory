import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:camstory/core/audio/audio_effect_catalog.dart';
import 'package:camstory/core/audio/audio_effect_processor.dart';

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
}
