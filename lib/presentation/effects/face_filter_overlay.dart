import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:face_detection_tflite/face_detection_tflite_native.dart' as mp;
import 'package:flutter/material.dart';
import 'package:flutter_litert/flutter_litert.dart' show CoverFitTransform;

import '../../core/ar/face_filter_preset.dart';
import '../../core/ar/skin_tone_preset.dart';

/// Live overlays use MediaPipe face mesh/iris landmarks and the semantic
/// face-skin probability mask. No geometric oval is used for skin grading.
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

  final List<mp.Face> faces;
  final Size sourceSize;
  final FaceFilterPreset preset;
  final SkinTonePreset skinTone;
  final double skinIntensity;
  final bool mirror;
  final ui.Image? skinMask;

  @override
  Widget build(BuildContext context) {
    if ((faces.isEmpty && skinMask == null) ||
        (preset.id == 'off' && (skinTone.id == 'off' || skinMask == null)) ||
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

  final List<mp.Face> faces;
  final Size sourceSize;
  final FaceFilterPreset preset;
  final SkinTonePreset skinTone;
  final double skinIntensity;
  final bool mirror;
  final ui.Image? skinMask;

  @override
  void paint(Canvas canvas, Size size) {
    final transform = CoverFitTransform.cover(
      sourceWidth: sourceSize.width,
      sourceHeight: sourceSize.height,
      viewWidth: size.width,
      viewHeight: size.height,
      mirror: mirror,
    );

    canvas.save();
    canvas.translate(transform.offsetX, transform.offsetY);
    if (transform.mirror) {
      canvas.translate(transform.scale * sourceSize.width, 0);
      canvas.scale(-transform.scale, transform.scale);
    } else {
      canvas.scale(transform.scale);
    }

    // The painter is a transparent overlay above the camera texture. Use
    // srcOver after applying the alpha mask; softLight on a transparent
    // CustomPaint layer made the previous skin tint effectively invisible.
    if (skinTone.id != 'off' && skinIntensity > 0 && skinMask != null) {
      final strength = (0.06 + skinIntensity * 0.22).clamp(0.0, 0.28).toDouble();
      final tint = skinTone.color.withValues(alpha: strength);
      canvas.drawImageRect(
        skinMask!,
        Rect.fromLTWH(0, 0, skinMask!.width.toDouble(), skinMask!.height.toDouble()),
        Rect.fromLTWH(0, 0, sourceSize.width, sourceSize.height),
        Paint()
          ..colorFilter = ColorFilter.mode(tint, BlendMode.srcIn)
          ..blendMode = BlendMode.srcOver
          ..filterQuality = FilterQuality.medium,
      );
    }

    if (preset.id == 'beauty_glow' && skinMask != null) {
      _drawBeautyGlow(canvas);
    }

    for (final face in faces) {
      // Use the smoothed face mesh for sticker bounds as well as contours.
      // The detector bounding box is raw and jitters even when landmarks have
      // already passed through FaceSmoother.
      final rect = _faceBounds(face);
      final leftEye = face.getContour(mp.FaceContourType.leftEye);
      final rightEye = face.getContour(mp.FaceContourType.rightEye);
      var roll = 0.0;
      if (leftEye != null && rightEye != null && leftEye.isNotEmpty && rightEye.isNotEmpty) {
        final leftCenter = _contourCenter(leftEye);
        final rightCenter = _contourCenter(rightEye);
        roll = math.atan2(rightCenter.dy - leftCenter.dy, rightCenter.dx - leftCenter.dx);
      }
      canvas.save();
      canvas.translate(rect.center.dx, rect.center.dy);
      canvas.rotate(roll);
      canvas.translate(-rect.center.dx, -rect.center.dy);
      _drawFacialFeature(canvas, face, rect);
      if (preset.id == 'off') {
        canvas.restore();
        continue;
      }

      final centerX = rect.center.dx;
      final top = rect.top;
      final width = rect.width;
      final height = rect.height;
      final stickerSize = (width * 0.42).clamp(28.0, 112.0).toDouble();
      final mainY = top - stickerSize * 0.52;

      switch (preset.id) {
        case 'dog':
        case 'puppy':
          _drawAnimalMask(canvas, face, rect, cat: false);
          break;
        case 'cat':
          _drawAnimalMask(canvas, face, rect, cat: true);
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
        case 'sunglasses':
          _drawGlasses(canvas, face, rect);
          break;
        case 'beauty_glow':
          // The skin segmentation glow is rendered once above the face loop.
          break;
        case 'sparkle':
          _emoji(canvas, '🌟', Offset(centerX, mainY), stickerSize * 0.62);
          _emoji(canvas, '✨', Offset(rect.left - width * 0.06, top + height * 0.3), stickerSize * 0.3);
          _emoji(canvas, '✨', Offset(rect.right + width * 0.06, top + height * 0.3), stickerSize * 0.3);
          _emoji(canvas, '✨', Offset(centerX, top + height * 0.82), stickerSize * 0.24);
          break;
      }
      canvas.restore();
    }
    canvas.restore();
  }

  Rect _faceBounds(mp.Face face) {
    final points = face.mesh?.points;
    if (points == null || points.isEmpty) {
      return Rect.fromLTRB(
        face.boundingBox.left,
        face.boundingBox.top,
        face.boundingBox.right,
        face.boundingBox.bottom,
      );
    }
    var left = points.first.x.toDouble();
    var right = left;
    var top = points.first.y.toDouble();
    var bottom = top;
    for (final point in points.skip(1)) {
      final x = point.x.toDouble();
      final y = point.y.toDouble();
      if (!x.isFinite || !y.isFinite) continue;
      left = math.min(left, x);
      right = math.max(right, x);
      top = math.min(top, y);
      bottom = math.max(bottom, y);
    }
    if (!left.isFinite || !top.isFinite || right <= left || bottom <= top) {
      return Rect.fromLTRB(
        face.boundingBox.left,
        face.boundingBox.top,
        face.boundingBox.right,
        face.boundingBox.bottom,
      );
    }
    return Rect.fromLTRB(left, top, right, bottom);
  }

  Offset _contourCenter(List<dynamic> points) {
    var x = 0.0;
    var y = 0.0;
    for (final point in points) {
      x += point.x;
      y += point.y;
    }
    return Offset(x / points.length, y / points.length);
  }

  void _drawBeautyGlow(Canvas canvas) {
    final mask = skinMask;
    if (mask == null) return;
    final source = Rect.fromLTWH(0, 0, mask.width.toDouble(), mask.height.toDouble());
    final destination = Rect.fromLTWH(0, 0, sourceSize.width, sourceSize.height);
    final tint = const Color(0xFFFFD6A5).withValues(alpha: 0.42);
    canvas.saveLayer(destination, Paint()..imageFilter = ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10));
    canvas.drawImageRect(
      mask,
      source,
      destination,
      Paint()
        ..colorFilter = ColorFilter.mode(tint, BlendMode.srcIn)
        ..blendMode = BlendMode.screen
        ..filterQuality = FilterQuality.medium,
    );
    canvas.restore();
    canvas.drawImageRect(
      mask,
      source,
      destination,
      Paint()
        ..colorFilter = ColorFilter.mode(tint.withValues(alpha: 0.20), BlendMode.srcIn)
        ..blendMode = BlendMode.srcOver
        ..filterQuality = FilterQuality.medium,
    );
  }

  void _drawAnimalMask(
    Canvas canvas,
    mp.Face face,
    Rect faceRect, {
    required bool cat,
  }) {
    final oval = face.getContour(mp.FaceContourType.face);
    if (oval == null || oval.length < 10) {
      _emoji(canvas, cat ? '🐱' : '🐶',
          Offset(faceRect.center.dx, faceRect.top), faceRect.width * 0.48);
      return;
    }

    final facePath = Path()..moveTo(oval.first.x, oval.first.y);
    for (final point in oval.skip(1)) {
      facePath.lineTo(point.x, point.y);
    }
    facePath.close();

    final bounds = facePath.getBounds();
    final fur = cat ? const Color(0xFFFFB8D7) : const Color(0xFFD9A66C);
    canvas.drawPath(
      facePath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            fur.withValues(alpha: 0.30),
            (cat ? const Color(0xFFFFE6F1) : const Color(0xFFFFE4C1))
                .withValues(alpha: 0.20),
          ],
        ).createShader(bounds),
    );
    canvas.drawPath(
      facePath,
      Paint()
        ..color = fur.withValues(alpha: 0.92)
        ..style = PaintingStyle.stroke
        ..strokeWidth = (bounds.width * 0.018).clamp(1.4, 3.2).toDouble(),
    );

    // Ears are positioned from the tracked face bounds, so they follow head
    // translation, scale and rotation with the live landmark mesh.
    final leftEar = Path()
      ..moveTo(bounds.left + bounds.width * 0.12, bounds.top + bounds.height * 0.22);
    final rightEar = Path()
      ..moveTo(bounds.right - bounds.width * 0.12, bounds.top + bounds.height * 0.22);
    if (cat) {
      leftEar
        ..lineTo(bounds.left + bounds.width * 0.13, bounds.top - bounds.height * 0.28)
        ..quadraticBezierTo(
          bounds.left + bounds.width * 0.26,
          bounds.top - bounds.height * 0.16,
          bounds.left + bounds.width * 0.39,
          bounds.top + bounds.height * 0.14,
        )
        ..close();
      rightEar
        ..lineTo(bounds.right - bounds.width * 0.13, bounds.top - bounds.height * 0.28)
        ..quadraticBezierTo(
          bounds.right - bounds.width * 0.26,
          bounds.top - bounds.height * 0.16,
          bounds.right - bounds.width * 0.39,
          bounds.top + bounds.height * 0.14,
        )
        ..close();
    } else {
      leftEar
        ..cubicTo(
          bounds.left - bounds.width * 0.26, bounds.top + bounds.height * 0.28,
          bounds.left - bounds.width * 0.16, bounds.top + bounds.height * 0.74,
          bounds.left + bounds.width * 0.20, bounds.top + bounds.height * 0.68,
        )
        ..quadraticBezierTo(
          bounds.left + bounds.width * 0.28,
          bounds.top + bounds.height * 0.42,
          bounds.left + bounds.width * 0.36,
          bounds.top + bounds.height * 0.18,
        )
        ..close();
      rightEar
        ..cubicTo(
          bounds.right + bounds.width * 0.26, bounds.top + bounds.height * 0.28,
          bounds.right + bounds.width * 0.16, bounds.top + bounds.height * 0.74,
          bounds.right - bounds.width * 0.20, bounds.top + bounds.height * 0.68,
        )
        ..quadraticBezierTo(
          bounds.right - bounds.width * 0.28,
          bounds.top + bounds.height * 0.42,
          bounds.right - bounds.width * 0.36,
          bounds.top + bounds.height * 0.18,
        )
        ..close();
    }
    final earPaint = Paint()..color = fur.withValues(alpha: 0.94);
    canvas.drawPath(leftEar, earPaint);
    canvas.drawPath(rightEar, earPaint);

    if (cat) {
      final inner = Paint()..color = const Color(0xFFFF6FAD).withValues(alpha: 0.70);
      final leftInner = Path()
        ..moveTo(bounds.left + bounds.width * 0.18, bounds.top + bounds.height * 0.08)
        ..lineTo(bounds.left + bounds.width * 0.19, bounds.top - bounds.height * 0.17)
        ..lineTo(bounds.left + bounds.width * 0.33, bounds.top + bounds.height * 0.13)
        ..close();
      final rightInner = Path()
        ..moveTo(bounds.right - bounds.width * 0.18, bounds.top + bounds.height * 0.08)
        ..lineTo(bounds.right - bounds.width * 0.19, bounds.top - bounds.height * 0.17)
        ..lineTo(bounds.right - bounds.width * 0.33, bounds.top + bounds.height * 0.13)
        ..close();
      canvas.drawPath(leftInner, inner);
      canvas.drawPath(rightInner, inner);
    }

    for (final eyeType in [
      mp.FaceContourType.leftEye,
      mp.FaceContourType.rightEye,
    ]) {
      final eye = face.getContour(eyeType);
      if (eye == null || eye.length < 6) continue;
      final eyePath = _closedPath(eye);
      canvas.drawPath(
        eyePath,
        Paint()..color = Colors.white.withValues(alpha: cat ? 0.32 : 0.24),
      );
      canvas.drawPath(
        eyePath,
        Paint()
          ..color = (cat ? const Color(0xFF7D4262) : const Color(0xFF68472E))
              .withValues(alpha: 0.66)
          ..style = PaintingStyle.stroke
          ..strokeWidth = (bounds.width * 0.009).clamp(0.8, 1.8).toDouble(),
      );
    }

    final nose = face.getContour(mp.FaceContourType.noseBottom);
    if (nose != null && nose.length >= 3) {
      final center = nose[nose.length ~/ 2];
      final noseColor = cat ? const Color(0xFFFF78B7) : const Color(0xFF50352A);
      final nosePath = Path()
        ..moveTo(center.x, center.y - bounds.height * 0.012)
        ..lineTo(center.x - bounds.width * 0.035, center.y + bounds.height * 0.018)
        ..quadraticBezierTo(
          center.x,
          center.y + bounds.height * 0.055,
          center.x + bounds.width * 0.035,
          center.y + bounds.height * 0.018,
        )
        ..close();
      canvas.drawPath(nosePath, Paint()..color = noseColor.withValues(alpha: 0.92));
      if (cat) {
        final whiskerPaint = Paint()
          ..color = const Color(0xFF8C5A72).withValues(alpha: 0.82)
          ..strokeWidth = (bounds.width * 0.008).clamp(0.8, 1.5).toDouble()
          ..strokeCap = StrokeCap.round;
        for (final direction in [-1.0, 1.0]) {
          for (var i = 0; i < 2; i++) {
            final y = center.y + bounds.height * (0.035 + i * 0.045);
            canvas.drawLine(
              Offset(center.x + direction * bounds.width * 0.05, y),
              Offset(center.x + direction * bounds.width * 0.30, y - bounds.height * 0.035 * (i == 0 ? 1 : -1)),
              whiskerPaint,
            );
          }
        }
      } else {
        final muzzlePaint = Paint()
          ..color = const Color(0xFFFFE9D1).withValues(alpha: 0.68);
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(center.x, center.y + bounds.height * 0.085),
            width: bounds.width * 0.32,
            height: bounds.height * 0.20,
          ),
          muzzlePaint,
        );
      }
    }
  }

  void _drawFacialFeature(Canvas canvas, mp.Face face, Rect faceRect) {
    final id = preset.id;
    final eyeColor = switch (id) {
      'eyes_blue' => const Color(0xFF35B9FF),
      'eyes_green' => const Color(0xFF45D58A),
      'eyes_hazel' => const Color(0xFFC58A43),
      'eyes_violet' => const Color(0xFFAA7BFF),
      _ => null,
    };

    final eyePair = face.eyes;
    if (eyePair != null) {
      for (final eye in [eyePair.leftEye, eyePair.rightEye]) {
        if (eye == null) continue;
        final irisPoints = eye.irisContour;
        if (eyeColor != null && irisPoints.length >= 3) {
          final irisPath = _closedPath(irisPoints);
          canvas.drawPath(
            irisPath,
            Paint()
              ..color = eyeColor.withValues(alpha: 0.82)
              ..style = PaintingStyle.fill,
          );
          final irisBounds = irisPath.getBounds();
          final irisCenter = Offset(eye.irisCenter.x, eye.irisCenter.y);
          canvas.drawCircle(
            irisCenter,
            (irisBounds.width * 0.13).clamp(1.0, 4.0).toDouble(),
            Paint()..color = const Color(0xFF11131A),
          );
          canvas.drawCircle(
            irisCenter - Offset(irisBounds.width * 0.12, irisBounds.height * 0.12),
            (irisBounds.width * 0.055).clamp(0.7, 2.0).toDouble(),
            Paint()..color = Colors.white.withValues(alpha: 0.9),
          );
        }

        if (id == 'eyes_big' || id == 'eyes_small') {
          final contour = eye.contour;
          if (contour.length >= 5) {
            final path = _closedPath(contour);
            final bounds = path.getBounds();
            final factor = id == 'eyes_big' ? 1.16 : 0.86;
            canvas.save();
            canvas.translate(bounds.center.dx, bounds.center.dy);
            canvas.scale(factor, factor);
            canvas.translate(-bounds.center.dx, -bounds.center.dy);
            canvas.drawPath(
              path,
              Paint()
                ..color = preset.accent.withValues(alpha: 0.78)
                ..style = PaintingStyle.stroke
                ..strokeWidth = (faceRect.width * 0.008).clamp(1.0, 2.6).toDouble(),
            );
            canvas.restore();
          }
        }
      }
    }

    if (id == 'nose_slim' || id == 'nose_button') {
      final bridge = face.getContour(mp.FaceContourType.noseBridge);
      final base = face.getContour(mp.FaceContourType.noseBottom);
      if (bridge != null && bridge.length >= 2) {
        _drawOpenContour(
          canvas,
          bridge,
          Paint()
            ..color = Colors.white.withValues(alpha: 0.72)
            ..style = PaintingStyle.stroke
            ..strokeWidth = (faceRect.width * 0.012).clamp(1.0, 2.4).toDouble()
            ..strokeCap = StrokeCap.round,
        );
      }
      if (base != null && base.length >= 2) {
        _drawOpenContour(
          canvas,
          base,
          Paint()
            ..color = const Color(0xFF8C514A).withValues(alpha: 0.55)
            ..style = PaintingStyle.stroke
            ..strokeWidth = (faceRect.width * 0.009).clamp(0.8, 1.8).toDouble().toDouble()
            ..strokeCap = StrokeCap.round,
        );
        if (id == 'nose_button') {
          final tip = base[base.length ~/ 2];
          canvas.drawCircle(
            Offset(tip.x, tip.y),
            (faceRect.width * 0.035).clamp(2.0, 6.0).toDouble(),
            Paint()..color = preset.accent.withValues(alpha: 0.35),
          );
        }
      }
    }

    if (id == 'lips_gloss' || id == 'lips_plump') {
      final upper = face.getContour(mp.FaceContourType.upperLipTop);
      final lower = face.getContour(mp.FaceContourType.lowerLipBottom);
      if (upper != null && lower != null &&
          upper.length >= 3 && lower.length >= 3) {
        final lipPath = Path()..moveTo(upper.first.x, upper.first.y);
        for (final point in upper.skip(1)) {
          lipPath.lineTo(point.x, point.y);
        }
        for (final point in lower.reversed) {
          lipPath.lineTo(point.x, point.y);
        }
        lipPath.close();
        canvas.drawPath(
          lipPath,
          Paint()
            ..color = (id == 'lips_gloss'
                    ? const Color(0xFFE94E82)
                    : const Color(0xFFCF3D70))
                .withValues(alpha: id == 'lips_gloss' ? 0.62 : 0.72)
            ..style = PaintingStyle.fill,
        );
        if (id == 'lips_gloss') {
          final highlight = Path()
            ..moveTo(upper[1].x, upper[1].y)
            ..quadraticBezierTo(
              upper[upper.length ~/ 2].x,
              upper[upper.length ~/ 2].y - faceRect.height * 0.012,
              upper[upper.length - 2].x,
              upper[upper.length - 2].y,
            );
          canvas.drawPath(
            highlight,
            Paint()
              ..color = Colors.white.withValues(alpha: 0.65)
              ..style = PaintingStyle.stroke
              ..strokeWidth = (faceRect.width * 0.009).clamp(0.8, 1.8)
              ..strokeCap = StrokeCap.round,
          );
        }
      }
    }
  }

  Path _closedPath(Iterable<dynamic> points) {
    final list = points.toList();
    final path = Path()..moveTo(list.first.x, list.first.y);
    for (final point in list.skip(1)) {
      path.lineTo(point.x, point.y);
    }
    return path..close();
  }

  void _drawOpenContour(Canvas canvas, List<dynamic> points, Paint paint) {
    if (points.length < 2) return;
    final path = Path()..moveTo(points.first.x, points.first.y);
    for (final point in points.skip(1)) {
      path.lineTo(point.x, point.y);
    }
    canvas.drawPath(path, paint);
  }

  void _emoji(Canvas canvas, String value, Offset center, double fontSize) {
    final painter = TextPainter(
      text: TextSpan(text: value, style: TextStyle(fontSize: fontSize)),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, center - Offset(painter.width / 2, painter.height / 2));
  }

  void _drawGlasses(Canvas canvas, mp.Face trackedFace, Rect face) {
    final leftEye = trackedFace.getContour(mp.FaceContourType.leftEye);
    final rightEye = trackedFace.getContour(mp.FaceContourType.rightEye);
    if (leftEye == null || rightEye == null ||
        leftEye.length < 5 || rightEye.length < 5) {
      _drawFallbackGlasses(canvas, face);
      return;
    }

    Rect contourBounds(List<dynamic> points) {
      var left = points.first.x.toDouble();
      var right = left;
      var top = points.first.y.toDouble();
      var bottom = top;
      for (final point in points.skip(1)) {
        final x = point.x.toDouble();
        final y = point.y.toDouble();
        left = math.min(left, x);
        right = math.max(right, x);
        top = math.min(top, y);
        bottom = math.max(bottom, y);
      }
      final padX = (right - left) * 0.10;
      final padY = (bottom - top) * 0.18;
      return Rect.fromLTRB(left - padX, top - padY, right + padX, bottom + padY);
    }

    final leftLens = contourBounds(leftEye);
    final rightLens = contourBounds(rightEye);
    final stroke = Paint()
      ..color = preset.accent.withValues(alpha: 0.96)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (face.width * 0.018).clamp(1.2, 3.2).toDouble()
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()
      ..color = preset.accent.withValues(alpha: 0.24)
      ..style = PaintingStyle.fill;

    for (final contour in [leftEye, rightEye]) {
      final path = _closedPath(contour);
      canvas.drawPath(path, fill);
      canvas.drawPath(path, stroke);
    }

    final bridgeY = (leftLens.center.dy + rightLens.center.dy) / 2;
    final bridge = Path()
      ..moveTo(leftLens.right, bridgeY)
      ..quadraticBezierTo(
        (leftLens.right + rightLens.left) / 2,
        bridgeY - face.height * 0.025,
        rightLens.left,
        bridgeY,
      );
    canvas.drawPath(bridge, stroke);

    final templePaint = Paint()
      ..color = preset.accent.withValues(alpha: 0.82)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (face.width * 0.012).clamp(0.9, 2.2).toDouble()
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(leftLens.left, leftLens.center.dy),
      Offset(face.left - face.width * 0.035, leftLens.center.dy - face.height * 0.025),
      templePaint,
    );
    canvas.drawLine(
      Offset(rightLens.right, rightLens.center.dy),
      Offset(face.right + face.width * 0.035, rightLens.center.dy - face.height * 0.025),
      templePaint,
    );
  }

  void _drawFallbackGlasses(Canvas canvas, Rect face) {
    final stroke = Paint()
      ..color = preset.accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = (face.width * 0.018).clamp(1.2, 3.2).toDouble();
    final y = face.top + face.height * 0.39;
    final width = face.width * 0.30;
    final height = face.height * 0.16;
    final left = Rect.fromCenter(
      center: Offset(face.center.dx - face.width * 0.18, y),
      width: width,
      height: height,
    );
    final right = Rect.fromCenter(
      center: Offset(face.center.dx + face.width * 0.18, y),
      width: width,
      height: height,
    );
    for (final lens in [left, right]) {
      final rrect = RRect.fromRectAndRadius(
        lens,
        Radius.circular((height * 0.25).clamp(3.0, 12.0)),
      );
      canvas.drawRRect(rrect, Paint()..color = preset.accent.withValues(alpha: 0.20));
      canvas.drawRRect(rrect, stroke);
    }
    canvas.drawLine(Offset(left.right, y), Offset(right.left, y), stroke);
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
