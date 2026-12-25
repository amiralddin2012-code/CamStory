import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:camstory/core/effects/effect_preset.dart';
import 'package:camstory/core/effects/still_image_renderer.dart';
import 'package:camstory/core/templates/capture_template.dart';

void main() {
  test('renders a JPEG with the selected effect and preserves dimensions', () {
    final source = img.Image(width: 8, height: 6);
    for (var y = 0; y < source.height; y++) {
      for (var x = 0; x < source.width; x++) {
        source.setPixelRgb(x, y, 180, 90, 35);
      }
    }

    final rendered = StillImageRenderer.renderJpeg(
      sourceBytes: img.encodePng(source),
      effect: EffectCatalog.golden,
      template: TemplateCatalog.clean,
    );
    final decoded = img.decodeImage(rendered);

    expect(decoded, isNotNull);
    expect(decoded!.width, 8);
    expect(decoded.height, 6);
    expect(rendered, isNotEmpty);
  });

  test('burns a selected story frame into the saved image', () {
    final source = img.Image(width: 160, height: 120);
    img.fill(source, color: img.ColorRgb8(30, 40, 50));

    final clean = StillImageRenderer.renderJpeg(
      sourceBytes: img.encodePng(source),
      effect: EffectCatalog.neutral,
      template: TemplateCatalog.clean,
    );
    final story = StillImageRenderer.renderJpeg(
      sourceBytes: img.encodePng(source),
      effect: EffectCatalog.neutral,
      template: TemplateCatalog.memory,
    );

    expect(story.length, greaterThan(clean.length));
    expect(img.decodeImage(story), isNotNull);
  });


  test('bakes monochrome effect into saved JPEG pixels', () {
    final source = img.Image(width: 64, height: 64);
    img.fill(source, color: img.ColorRgb8(220, 40, 20));

    final rendered = StillImageRenderer.renderJpeg(
      sourceBytes: img.encodePng(source),
      effect: EffectCatalog.mono,
      template: TemplateCatalog.clean,
      quality: 100,
    );
    final decoded = img.decodeImage(rendered)!;
    final pixel = decoded.getPixel(32, 32);

    expect((pixel.r - pixel.g).abs(), lessThan(18));
    expect((pixel.g - pixel.b).abs(), lessThan(18));
  });

  test('zero effect intensity exports the original color look', () {
    final source = img.Image(width: 32, height: 32);
    img.fill(source, color: img.ColorRgb8(180, 90, 35));

    final neutral = StillImageRenderer.renderJpeg(
      sourceBytes: img.encodePng(source),
      effect: EffectCatalog.neutral,
      template: TemplateCatalog.clean,
      quality: 100,
    );
    final disabledLook = StillImageRenderer.renderJpeg(
      sourceBytes: img.encodePng(source),
      effect: EffectCatalog.vivid,
      template: TemplateCatalog.clean,
      quality: 100,
      intensity: 0,
    );

    final a = img.decodeImage(neutral)!.getPixel(16, 16);
    final b = img.decodeImage(disabledLook)!.getPixel(16, 16);
    expect((a.r - b.r).abs(), lessThanOrEqualTo(1));
    expect((a.g - b.g).abs(), lessThanOrEqualTo(1));
    expect((a.b - b.b).abs(), lessThanOrEqualTo(1));
  });

  test('does not crash when a template is applied to a tiny image', () {
    final source = img.Image(width: 12, height: 10);
    img.fill(source, color: img.ColorRgb8(30, 40, 50));

    final rendered = StillImageRenderer.renderJpeg(
      sourceBytes: img.encodePng(source),
      effect: EffectCatalog.neutral,
      template: TemplateCatalog.memory,
    );

    expect(img.decodeImage(rendered), isNotNull);
  });

  test('rejects invalid JPEG input', () {
    expect(
      () => StillImageRenderer.renderJpeg(
        sourceBytes: Uint8List.fromList([1, 2, 3]),
        effect: EffectCatalog.neutral,
        template: TemplateCatalog.clean,
      ),
      throwsFormatException,
    );
  });
}
