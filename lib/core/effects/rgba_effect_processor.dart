import 'dart:typed_data';

import 'effect_preset.dart';

/// Applies a 4x5 color matrix to an unpremultiplied RGBA byte frame.
///
/// Input is tightly packed RGBA8888. The caller owns decoding camera/image
/// formats into this layout; CameraImage YUV planes must not be passed directly.
abstract final class RgbaEffectProcessor {
  static Uint8List apply({
    required Uint8List rgba,
    required int width,
    required int height,
    required EffectPreset preset,
  }) {
    if (width <= 0 || height <= 0) {
      throw ArgumentError('Frame width and height must be positive.');
    }
    final expectedLength = width * height * 4;
    if (rgba.length != expectedLength) {
      throw ArgumentError.value(
        rgba.length,
        'rgba.length',
        'Expected $expectedLength bytes for a $width x $height RGBA frame.',
      );
    }
    final matrix = preset.matrix;
    if (matrix.length != 20) {
      throw ArgumentError('A color matrix must contain exactly 20 values.');
    }

    final output = Uint8List(expectedLength);
    for (var offset = 0; offset < expectedLength; offset += 4) {
      final red = rgba[offset].toDouble();
      final green = rgba[offset + 1].toDouble();
      final blue = rgba[offset + 2].toDouble();
      final alpha = rgba[offset + 3].toDouble();

      output[offset] = _channel(
        matrix[0] * red + matrix[1] * green + matrix[2] * blue +
            matrix[3] * alpha + matrix[4],
      );
      output[offset + 1] = _channel(
        matrix[5] * red + matrix[6] * green + matrix[7] * blue +
            matrix[8] * alpha + matrix[9],
      );
      output[offset + 2] = _channel(
        matrix[10] * red + matrix[11] * green + matrix[12] * blue +
            matrix[13] * alpha + matrix[14],
      );
      output[offset + 3] = _channel(
        matrix[15] * red + matrix[16] * green + matrix[17] * blue +
            matrix[18] * alpha + matrix[19],
      );
    }
    return output;
  }

  static int _channel(double value) => value.round().clamp(0, 255).toInt();
}
