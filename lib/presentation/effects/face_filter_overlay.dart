import 'package:flutter/material.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import '../../core/ar/face_filter_preset.dart';
import '../../core/ar/skin_tone_preset.dart';

/// Renders face-anchored AR stickers and a soft skin-tone grade in preview.
/// Skin grading uses a face-shaped mask with eye/mouth cut-outs; it is a
/// lightweight preview effect, not pixel-accurate semantic skin segmentation.
class FaceFilterOverlay extends StatelessWidget {
  const FaceFilterOverlay({
    super.key,
    required this.faces,
    required this.sourceSize,
    required this.preset,
    required this.skinTone,
    required this.skinIntensity,
    required this.mirror,
  });

  final List<Face> faces;
  final Size sourceSize;
  final FaceFilterPreset preset;
  final SkinTonePreset skinTone;
  final double skinIntensity;
  final bool mirror;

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
  });

  final List<Face> faces;
  final Size sourceSize;
  final FaceFilterPreset preset;
  final SkinTonePreset skinTone;
  final double skinIntensity;
  final bool mirror;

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

    for (final face in faces) {
      final rect = face.boundingBox;
      if (skinTone.id != 'off' && skinIntensity > 0) {
        _drawSkinTone(canvas, face, rect);
      }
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

  void _drawSkinTone(Canvas canvas, Face face, Rect faceRect) {
    final mask = Path()..fillType = PathFillType.evenOdd;
    final skinOval = Rect.fromLTRB(
      faceRect.left + faceRect.width * 0.09,
      faceRect.top + faceRect.height * 0.07,
      faceRect.right - faceRect.width * 0.09,
      faceRect.bottom - faceRect.height * 0.025,
    );
    mask.addOval(skinOval);

    // Keep eyes and mouth clear so the tint does not flatten facial details.
    final leftEye = face.landmarks[FaceLandmarkType.leftEye]?.position;
    final rightEye = face.landmarks[FaceLandmarkType.rightEye]?.position;
    final mouth = face.landmarks[FaceLandmarkType.mouthBottom]?.position;
    if (leftEye != null) {
      mask.addOval(Rect.fromCenter(
        center: Offset(leftEye.x.toDouble(), leftEye.y.toDouble()),
        width: faceRect.width * 0.19,
        height: faceRect.height * 0.105,
      ));
    }
    if (rightEye != null) {
      mask.addOval(Rect.fromCenter(
        center: Offset(rightEye.x.toDouble(), rightEye.y.toDouble()),
        width: faceRect.width * 0.19,
        height: faceRect.height * 0.105,
      ));
    }
    if (mouth != null) {
      mask.addOval(Rect.fromCenter(
        center: Offset(mouth.x.toDouble(), mouth.y.toDouble()),
        width: faceRect.width * 0.28,
        height: faceRect.height * 0.12,
      ));
    }

    final strength = (0.10 + skinIntensity * 0.34).clamp(0.0, 0.46);
    final base = skinTone.color;
    final paint = Paint()
      ..style = PaintingStyle.fill
      ..blendMode = BlendMode.softLight
      ..shader = RadialGradient(
        center: const Alignment(0, -0.15),
        radius: 0.78,
        colors: [
          base.withOpacity(strength),
          base.withOpacity(strength * 0.78),
          base.withOpacity(strength * 0.24),
        ],
        stops: const [0.0, 0.68, 1.0],
      ).createShader(skinOval);
    canvas.drawPath(mask, paint);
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
      oldDelegate.mirror != mirror;
}
