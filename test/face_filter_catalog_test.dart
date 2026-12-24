import 'package:flutter_test/flutter_test.dart';
import 'package:camstory/core/ar/face_filter_preset.dart';

void main() {
  group('FaceFilterCatalog', () {
    test('provides sticker and mesh-based beauty effects plus the off state', () {
      expect(FaceFilterCatalog.values, hasLength(19));
    });

    test('all filter identifiers are unique', () {
      final ids = FaceFilterCatalog.values.map((preset) => preset.id).toList();
      expect(ids.toSet(), hasLength(ids.length));
    });

    test('unknown identifiers safely disable face effects', () {
      expect(FaceFilterCatalog.byId('not-a-filter').id, 'off');
    });

    test('every active effect has a visible sticker asset', () {
      for (final preset in FaceFilterCatalog.values.where((item) => item.id != 'off')) {
        expect(preset.emoji, isNotEmpty, reason: preset.id);
        expect(preset.name, isNotEmpty, reason: preset.id);
      }
    });
  });
}
