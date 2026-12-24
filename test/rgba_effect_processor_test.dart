import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:camstory/core/effects/effect_preset.dart';
import 'package:camstory/core/effects/rgba_effect_processor.dart';

void main() {
  test('natural preset preserves an RGBA frame', () {
    final input = Uint8List.fromList([12, 80, 190, 255]);
    final output = RgbaEffectProcessor.apply(
      rgba: input,
      width: 1,
      height: 1,
      preset: EffectCatalog.neutral,
    );
    expect(output, input);
  });

  test('mono preset produces equal RGB channels and preserves alpha', () {
    final output = RgbaEffectProcessor.apply(
      rgba: Uint8List.fromList([255, 0, 0, 77]),
      width: 1,
      height: 1,
      preset: EffectCatalog.mono,
    );
    expect(output[0], output[1]);
    expect(output[1], output[2]);
    expect(output[3], 77);
  });

  test('rejects invalid frame dimensions', () {
    expect(
      () => RgbaEffectProcessor.apply(
        rgba: Uint8List(4),
        width: 0,
        height: 1,
        preset: EffectCatalog.neutral,
      ),
      throwsArgumentError,
    );
  });

  test('rejects byte lengths that do not match dimensions', () {
    expect(
      () => RgbaEffectProcessor.apply(
        rgba: Uint8List(3),
        width: 1,
        height: 1,
        preset: EffectCatalog.neutral,
      ),
      throwsArgumentError,
    );
  });
}
