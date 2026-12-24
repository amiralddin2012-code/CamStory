import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import '../../core/ar/face_filter_preset.dart';
import '../../core/ar/skin_tone_preset.dart';

/// Renders face-anchored AR stickers and a semantic per-pixel face-skin mask.
/// The mask is produced by MediaPipe's multiclass model; only its face-skin
/// probability channel is tinted, leaving hair, eyes, clothes and background out.
class FaceFilterOverlay extends StatelessWidget {
  const FaceFilterOverlay({
    super.key,
    required this.faces,
    required this.sourceSize,
    required this.preset,
    required this.skinTone,
    required this.skinIntensity,
    required this.mirror,
    this.skinMask,
  });

  final List<Face> faces;
  final Size sourceSize;
  final FaceFilterPreset preset;
  final SkinTonePreset skinTone;
  final double skinIntensity;
  final bool mirror;
  final ui.Image? skinMask;

  @override
  Widget build(BuildContext context) {
    if (faces.isEmpty ||
        (preset.id == 'off' && skinTone.id == 'off') ||
        sourceSize.width <= 0 ||
        sourceSize.height <= 0) {
      return const SizedBox.expand();
    }
    return IgnorePointer(
      child: CustomPaint(
        painter: _FaceStickerPainter(
          faces: faces,
          sourceSize: sourceSize,
          preset: preset,
          skinTone: skinTone,
          skinIntensity: skinIntensity.clamp(0.0, 1.0).toDouble(),
          mirror: mirror,
          skinMask: skinMask,
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _FaceStickerPainter extends CustomPainter {
  const _FaceStickerPainter({
    required this.faces,
    required this.sourceSize,
    required this.preset,
    required this.skinTone,
    required this.skinIntensity,
    required this.mirror,
    this.skinMask,
  });

  final List<Face> faces;
  final Size sourceSize;
  final FaceFilterPreset preset;
  final SkinTonePreset skinTone;
  final double skinIntensity;
  final bool mirror;
  final ui.Image? skinMask;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = (size.width / sourceSize.width)
        .clamp(size.height / sourceSize.height, double.infinity).toDouble();
    final dx = (size.width - sourceSize.width * scale) / 2;
    final dy = (size.height - sourceSize.height * scale) / 2;

    canvas.save();
    if (mirror) {
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
    canvas.translate(dx, dy);
    canvas.scale(scale);

    if (skinTone.id != 'off' && skinIntensity > 0 && skinMask != null) {
      final strength = (0.10 + skinIntensity * 0.34).clamp(0.0, 0.46);
      final tint = skinTone.color.withValues(alpha: strength);
      canvas.drawImageRect(
        skinMask!,
        Rect.fromLTWH(0, 0, skinMask!.width.toDouble(), skinMask!.height.toDouble()),
        Rect.fromLTWH(0, 0, sourceSize.width, sourceSize.height),
        Paint()
          ..colorFilter = ColorFilter.mode(tint, BlendMode.srcIn)
          ..blendMode = BlendMode.softLight
          ..filterQuality = FilterQuality.medium,
      );
    }

    for (final face in faces) {
      final rect = face.boundingBox;
      if (preset.id == 'off') continue;

      final centerX = rect.center.dx;
      final top = rect.top;
      final width = rect.width;
      final height = rect.height;
      final stickerSize = (width * 0.42).clamp(28.0, 112.0).toDouble();
      final mainY = top - stickerSize * 0.52;

      switch (preset.id) {
        case 'puppy':
          _emoji(canvas, preset.emoji, Offset(centerX, mainY), stickerSize);
          _emoji(canvas, '🐽', Offset(centerX, top + height * 0.57), stickerSize * 0.38);
          break;
        case 'cat':
          _emoji(canvas, preset.emoji, Offset(centerX, mainY), stickerSize);
          _emoji(canvas, '✨', Offset(rect.left, top + height * 0.25), stickerSize * 0.28);
          _emoji(canvas, '✨', Offset(rect.right, top + height * 0.25), stickerSize * 0.28);
          break;
        case 'crown':
          _emoji(canvas, preset.emoji, Offset(centerX, top - stickerSize * 0.48), stickerSize * 0.9);
          _emoji(canvas, '✨', Offset(centerX - width * 0.42, top - stickerSize * 0.15), stickerSize * 0.25);
          _emoji(canvas, '✨', Offset(centerX + width * 0.42, top - stickerSize * 0.15), stickerSize * 0.25);
          break;
        case 'hearts':
          _emoji(canvas, '💖', Offset(rect.left + width * 0.12, top + height * 0.42), stickerSize * 0.34);
          _emoji(canvas, '💕', Offset(rect.right - width * 0.12, top + height * 0.42), stickerSize * 0.34);
          _emoji(canvas, '💗', Offset(centerX, mainY), stickerSize * 0.42);
          break;
        case 'butterfly':
          _emoji(canvas, '🦋', Offset(centerX - width * 0.23, top - stickerSize * 0.15), stickerSize * 0.48);
          _emoji(canvas, '🦋', Offset(centerX + width * 0.23, top - stickerSize * 0.15), stickerSize * 0.48);
          break;
        case 'alien':
          _emoji(canvas, '👽', Offset(centerX, mainY), stickerSize * 0.95);
          _emoji(canvas, '💫', Offset(centerX - width * 0.42, top + height * 0.18), stickerSize * 0.25);
          _emoji(canvas, '💫', Offset(centerX + width * 0.42, top + height * 0.18), stickerSize * 0.25);
          break;
        case 'cool':
          _drawGlasses(canvas, rect);
          break;
        case 'sparkle':
          _emoji(canvas, '🌟', Offset(centerX, mainY), stickerSize * 0.62);
          _emoji(canvas, '✨', Offset(rect.left - width * 0.06, top + height * 0.3), stickerSize * 0.3);
          _emoji(canvas, '✨', Offset(rect.right + width * 0.06, top + height * 0.3), stickerSize * 0.3);
          _emoji(canvas, '✨', Offset(centerX, top + height * 0.82), stickerSize * 0.24);
          break;
      }
    }
    canvas.restore();
  }

  void _emoji(Canvas canvas, String value, Offset center, double fontSize) {
    final painter = TextPainter(
      text: TextSpan(text: value, style: TextStyle(fontSize: fontSize)),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, center - Offset(painter.width / 2, painter.height / 2));
  }

  void _drawGlasses(Canvas canvas, Rect face) {
    final paint = Paint()
      ..color = preset.accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = (face.width * 0.025).clamp(1.5, 4.0).toDouble();
    final y = face.top + face.height * 0.39;
    final lensWidth = face.width * 0.31;
    final lensHeight = face.height * 0.17;
    final left = Rect.fromCenter(
      center: Offset(face.center.dx - face.width * 0.18, y),
      width: lensWidth,
      height: lensHeight,
    );
    final right = Rect.fromCenter(
      center: Offset(face.center.dx + face.width * 0.18, y),
      width: lensWidth,
      height: lensHeight,
    );
    canvas.drawRRect(RRect.fromRectAndRadius(left, const Radius.circular(12)), paint);
    canvas.drawRRect(RRect.fromRectAndRadius(right, const Radius.circular(12)), paint);
    canvas.drawLine(Offset(left.right, y), Offset(right.left, y), paint);
    final fill = Paint()..color = preset.accent.withOpacity(0.20);
    canvas.drawRRect(RRect.fromRectAndRadius(left, const Radius.circular(12)), fill);
    canvas.drawRRect(RRect.fromRectAndRadius(right, const Radius.circular(12)), fill);
  }

  @override
  bool shouldRepaint(covariant _FaceStickerPainter oldDelegate) =>
      oldDelegate.faces != faces ||
      oldDelegate.preset.id != preset.id ||
      oldDelegate.skinTone.id != skinTone.id ||
      oldDelegate.skinIntensity != skinIntensity ||
      oldDelegate.sourceSize != sourceSize ||
      oldDelegate.mirror != mirror ||
      oldDelegate.skinMask != skinMask;
}
