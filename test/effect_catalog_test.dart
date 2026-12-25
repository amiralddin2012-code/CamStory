import 'package:flutter_test/flutter_test.dart';
import 'package:camstory/core/effects/effect_preset.dart';

void main() {
  group('EffectCatalog', () {
    test('contains thirteen curated looks', () {
      expect(EffectCatalog.values, hasLength(13));
    });

    test('contains unique stable identifiers', () {
      final ids = EffectCatalog.values.map((preset) => preset.id).toList();
      expect(ids.toSet().length, ids.length);
    });

    test('all color matrices contain 20 values', () {
      for (final preset in EffectCatalog.values) {
        expect(preset.matrix, hasLength(20), reason: preset.id);
      }
    });

    test('zero intensity produces the neutral identity matrix', () {
      expect(EffectCatalog.vivid.matrixAt(0), orderedEquals(EffectCatalog.neutral.matrix));
    });

    test('full intensity preserves the preset matrix', () {
      expect(EffectCatalog.golden.matrixAt(1), orderedEquals(EffectCatalog.golden.matrix));
    });

    test('intensity is clamped to the supported range', () {
      expect(EffectCatalog.golden.matrixAt(-1), orderedEquals(EffectCatalog.neutral.matrix));
      expect(EffectCatalog.golden.matrixAt(2), orderedEquals(EffectCatalog.golden.matrix));
    });

    test('unknown preset safely falls back to natural', () {
      expect(EffectCatalog.byId('missing').id, EffectCatalog.neutral.id);
    });
  });
}
