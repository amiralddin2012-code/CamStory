import 'dart:typed_data';

import 'package:image/image.dart' as img;

import '../templates/capture_template.dart';
import 'effect_preset.dart';

/// Renders the selected live-look color matrix and story frame into a JPEG.
///
/// This engine operates on the captured still image, so its output is the
/// actual saved file rather than a preview-only Flutter widget.
abstract final class StillImageRenderer {
  static Uint8List renderJpeg({
    required Uint8List sourceBytes,
    required EffectPreset effect,
    required CaptureTemplate template,
    int quality = 92,
  }) {
    if (quality < 1 || quality > 100) {
      throw ArgumentError.value(quality, 'quality', 'Must be 1..100.');
    }
    final decoded = img.decodeImage(sourceBytes);
    if (decoded == null) {
      throw const FormatException('Captured image is not a supported image.');
    }

    final output = img.Image(
      width: decoded.width,
      height: decoded.height,
      numChannels: 4,
    );
    final matrix = effect.matrix;
    if (matrix.length != 20) {
      throw ArgumentError('A color matrix must contain exactly 20 values.');
    }

    for (var y = 0; y < decoded.height; y++) {
      for (var x = 0; x < decoded.width; x++) {
        final pixel = decoded.getPixel(x, y);
        final red = pixel.r.toDouble();
        final green = pixel.g.toDouble();
        final blue = pixel.b.toDouble();
        final alpha = pixel.a.toDouble();
        output.setPixelRgba(
          x,
          y,
          _channel(matrix[0] * red + matrix[1] * green +
              matrix[2] * blue + matrix[3] * alpha + matrix[4]),
          _channel(matrix[5] * red + matrix[6] * green +
              matrix[7] * blue + matrix[8] * alpha + matrix[9]),
          _channel(matrix[10] * red + matrix[11] * green +
              matrix[12] * blue + matrix[13] * alpha + matrix[14]),
          _channel(matrix[15] * red + matrix[16] * green +
              matrix[17] * blue + matrix[18] * alpha + matrix[19]),
        );
      }
    }

    if (template.showFrame) {
      _drawTemplate(output, template);
    }
    return Uint8List.fromList(img.encodeJpg(output, quality: quality));
  }

  static void _drawTemplate(img.Image image, CaptureTemplate template) {
    final shortestSide = image.width < image.height ? image.width : image.height;
    final inset = (shortestSide * 0.035).round().clamp(4, 80);
    final thickness = (shortestSide * 0.004).round().clamp(2, 12);
    final accent = img.ColorRgb8(
      template.accent.red,
      template.accent.green,
      template.accent.blue,
    );
    final shadow = img.ColorRgb8(0, 0, 0);
    final right = image.width - inset - 1;
    final bottom = image.height - inset - 1;

    for (var i = 0; i < thickness; i++) {
      img.drawRect(
        image,
        x1: inset + i,
        y1: inset + i,
        x2: right - i,
        y2: bottom - i,
        color: accent,
      );
    }

    final font = img.arial24;
    final scale = (shortestSide / 480).clamp(0.7, 3.0);
    final headline = template.headline;
    final caption = template.caption;
    final textX = inset + (shortestSide * 0.035).round();
    final headlineY = bottom - (shortestSide * 0.16).round();
    final captionY = bottom - (shortestSide * 0.09).round();
    final scaledFont = img.BitmapFont.from(font);
    final fontSize = (24 * scale).round().clamp(12, 72);

    // Keep typography legible on both portrait and landscape captures.
    img.drawString(
      image,
      headline,
      font: scaledFont,
      x: textX,
      y: headlineY,
      color: accent,
      wrap: true,
    );
    img.drawString(
      image,
      caption,
      font: scaledFont,
      x: textX,
      y: captionY,
      color: shadow,
      wrap: true,
    );
    // A small accent marker reinforces the template even when text is empty.
    if (fontSize > 0) {
      img.fillRect(
        image,
        x1: textX,
        y1: captionY - 5,
        x2: textX + (shortestSide * 0.12).round(),
        y2: captionY - 3,
        color: accent,
      );
    }
  }

  static int _channel(double value) => value.round().clamp(0, 255).toInt();
}
