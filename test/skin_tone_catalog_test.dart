import 'package:flutter_test/flutter_test.dart';
import 'package:camstory/core/ar/skin_tone_preset.dart';

void main() {
  group('SkinToneCatalog', () {
    test('provides a useful range of natural-looking color grades', () {
      expect(SkinToneCatalog.values, hasLength(13));
      expect(SkinToneCatalog.values.map((tone) => tone.id).toSet(),
          hasLength(SkinToneCatalog.values.length));
    });

    test('includes golden, bronze, tan and deep tan looks', () {
      final ids = SkinToneCatalog.values.map((tone) => tone.id).toSet();
      expect(ids, containsAll(['golden', 'bronze', 'tan', 'deep_tan']));
    });

    test('unknown identifiers safely fall back to natural', () {
      expect(SkinToneCatalog.byId('missing').id, 'natural');
    });

    test('off preset is transparent', () {
      expect(SkinToneCatalog.off.color.alpha, 0);
    });
  });
}
