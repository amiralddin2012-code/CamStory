import 'dart:typed_data';

import 'package:camstory/engine/algorithms/background_math.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BackgroundMath', () {
    test('refines a hard edge with a soft transition', () {
      final source = Uint8List.fromList([
        0, 0, 0, 255, 255,
        0, 0, 0, 255, 255,
        0, 0, 0, 255, 255,
      ]);
      final result = BackgroundMath.refineMask(
        mask: source,
        width: 5,
        height: 3,
        blurRadius: 1,
        lowThreshold: 0,
        highThreshold: 255,
      );
      expect(result, hasLength(source.length));
      expect(result[0], 0);
      expect(result[4], 255);
      expect(result[2], greaterThan(0));
      expect(result[2], lessThan(255));
    });

    test('zero-radius mode applies a smooth threshold without changing size', () {
      final result = BackgroundMath.refineMask(
        mask: Uint8List.fromList([0, 128, 255]),
        width: 3,
        height: 1,
        blurRadius: 0,
        lowThreshold: 64,
        highThreshold: 192,
      );
      expect(result, hasLength(3));
      expect(result.first, 0);
      expect(result.last, 255);
      expect(result[1], greaterThan(0));
      expect(result[1], lessThan(255));
    });

    test('composites foreground and background by refined alpha', () {
      final foreground = Uint8List.fromList([255, 0, 0, 255, 255, 0, 0, 255]);
      final background = Uint8List.fromList([0, 0, 255, 255, 0, 0, 255, 255]);
      final output = BackgroundMath.compositeRgba(
        foreground: foreground,
        background: background,
        mask: Uint8List.fromList([255, 0]),
        width: 2,
        height: 1,
      );
      expect(output, orderedEquals([255, 0, 0, 255, 0, 0, 255, 255]));
    });

    test('rejects malformed buffers and thresholds', () {
      expect(
        () => BackgroundMath.refineMask(
          mask: Uint8List(2), width: 2, height: 2,
        ),
        throwsArgumentError,
      );
      expect(
        () => BackgroundMath.refineMask(
          mask: Uint8List(4), width: 2, height: 2,
          lowThreshold: 200, highThreshold: 100,
        ),
        throwsArgumentError,
      );
    });
  });
}
