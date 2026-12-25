import 'package:flutter_test/flutter_test.dart';
import 'package:camstory/core/camera/zoom_presets.dart';

void main() {
  group('ZoomPresets', () {
    test('shows only presets supported by the active camera', () {
      expect(ZoomPresets.supported(1.0, 3.0), <double>[1.0, 2.0, 3.0]);
      expect(ZoomPresets.supported(1.0, 4.0), <double>[1.0, 2.0, 3.0]);
      expect(ZoomPresets.supported(1.0, 8.0), <double>[1.0, 2.0, 3.0, 5.0]);
    });

    test('does not expose 1x when the sensor minimum is higher', () {
      expect(ZoomPresets.supported(1.5, 5.0), <double>[2.0, 3.0, 5.0]);
    });

    test('clamps slider values to the reported range', () {
      expect(ZoomPresets.clamp(5.0, 1.0, 3.0), 3.0);
      expect(ZoomPresets.clamp(0.5, 1.0, 5.0), 1.0);
      expect(ZoomPresets.clamp(2.4, 1.0, 5.0), 2.4);
    });

    test('caps selfie and rear zoom independently', () {
      expect(ZoomPresets.capForLens(12.0, frontCamera: true), 5.0);
      expect(ZoomPresets.capForLens(12.0, frontCamera: false), 10.0);
      expect(ZoomPresets.capForLens(4.0, frontCamera: false), 4.0);
    });

    test('handles invalid hardware capability values safely', () {
      expect(ZoomPresets.supported(double.nan, 5.0), isEmpty);
      expect(ZoomPresets.supported(2.0, 1.0), isEmpty);
      expect(ZoomPresets.clamp(3.0, 2.0, 1.0), 1.0);
    });
  });
}
