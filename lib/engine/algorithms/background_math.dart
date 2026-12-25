import 'dart:typed_data';

/// Lightweight CPU mask refinement and RGBA compositing primitives.
///
/// All masks are tightly packed, single-channel confidence bytes (0..255).
/// The implementation uses separable filtering to keep the cost linear in the
/// number of pixels; it deliberately avoids radius-squared per-pixel kernels.
abstract final class BackgroundMath {
  static Uint8List refineMask({
    required Uint8List mask,
    required int width,
    required int height,
    int blurRadius = 1,
    int lowThreshold = 32,
    int highThreshold = 224,
  }) {
    _validateMask(mask, width, height);
    if (blurRadius < 0 || blurRadius > 4) {
      throw ArgumentError.value(blurRadius, 'blurRadius', 'Must be 0..4.');
    }
    if (lowThreshold < 0 || highThreshold > 255 ||
        lowThreshold >= highThreshold) {
      throw ArgumentError('Thresholds must satisfy 0 <= low < high <= 255.');
    }
    if (blurRadius == 0) {
      return Uint8List.fromList(mask.map((v) => _smooth(v, lowThreshold, highThreshold)).toList());
    }

    final horizontal = Uint8List(mask.length);
    final output = Uint8List(mask.length);
    final weights = _weights(blurRadius);
    final weightSum = weights.fold<int>(0, (sum, value) => sum + value);
    for (var y = 0; y < height; y++) {
      final row = y * width;
      for (var x = 0; x < width; x++) {
        var sum = 0;
        for (var k = -blurRadius; k <= blurRadius; k++) {
          final sx = (x + k).clamp(0, width - 1).toInt();
          sum += mask[row + sx] * weights[k + blurRadius];
        }
        horizontal[row + x] = (sum / weightSum).round();
      }
    }
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        var sum = 0;
        for (var k = -blurRadius; k <= blurRadius; k++) {
          final sy = (y + k).clamp(0, height - 1).toInt();
          sum += horizontal[sy * width + x] * weights[k + blurRadius];
        }
        output[y * width + x] = _smooth(
          (sum / weightSum).round(),
          lowThreshold,
          highThreshold,
        );
      }
    }
    return output;
  }

  /// Alpha-composites two tightly packed RGBA8888 images using a grayscale
  /// foreground mask. A value of 255 selects foreground; 0 selects background.
  static Uint8List compositeRgba({
    required Uint8List foreground,
    required Uint8List background,
    required Uint8List mask,
    required int width,
    required int height,
  }) {
    _validateMask(mask, width, height);
    final rgbaLength = width * height * 4;
    if (foreground.length != rgbaLength || background.length != rgbaLength) {
      throw ArgumentError('Foreground and background must be width*height*4 RGBA bytes.');
    }
    final output = Uint8List(rgbaLength);
    for (var pixel = 0; pixel < mask.length; pixel++) {
      final offset = pixel * 4;
      final alpha = mask[pixel] / 255.0;
      final inverse = 1.0 - alpha;
      for (var channel = 0; channel < 4; channel++) {
        output[offset + channel] = (
          foreground[offset + channel] * alpha +
          background[offset + channel] * inverse
        ).round().clamp(0, 255).toInt();
      }
    }
    return output;
  }

  static List<int> _weights(int radius) {
    // Binomial/Gaussian-like weights: radius 1 => 1,2,1; radius 2 => 1,4,6,4,1.
    if (radius == 1) return const [1, 2, 1];
    if (radius == 2) return const [1, 4, 6, 4, 1];
    if (radius == 3) return const [1, 6, 15, 20, 15, 6, 1];
    return const [1, 8, 28, 56, 70, 56, 28, 8, 1];
  }

  static int _smooth(int value, int low, int high) {
    final t = ((value - low) / (high - low)).clamp(0.0, 1.0);
    final eased = t * t * (3.0 - 2.0 * t);
    return (eased * 255).round().clamp(0, 255).toInt();
  }

  static void _validateMask(Uint8List mask, int width, int height) {
    if (width <= 0 || height <= 0) {
      throw ArgumentError('Mask width and height must be positive.');
    }
    if (mask.length != width * height) {
      throw ArgumentError('Mask length must equal width*height.');
    }
  }
}
