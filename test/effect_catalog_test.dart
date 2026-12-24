import 'package:flutter_test/flutter_test.dart';
import 'package:camstory/core/effects/effect_preset.dart';

void main() {
  group('EffectCatalog', () {
    test('contains nine curated looks', () {
      expect(EffectCatalog.values, hasLength(9));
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

    test('unknown preset safely falls back to natural', () {
      expect(EffectCatalog.byId('missing').id, EffectCatalog.neutral.id);
    });
  });
}
