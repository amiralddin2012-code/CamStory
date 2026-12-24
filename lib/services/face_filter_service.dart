import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:camera/camera.dart';
import 'package:face_detection_tflite/face_detection_tflite.dart' as mp;
import 'package:flutter/services.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:image/image.dart' as img;

class FaceDetectionFrame {
  const FaceDetectionFrame({
    required this.faces,
    required this.imageSize,
    this.skinMask,
  });

  final List<Face> faces;
  /// Dimensions after applying the sensor rotation supplied to ML Kit.
  final Size imageSize;
  /// Per-pixel face-skin probability mask, aligned to [imageSize].
  final ui.Image? skinMask;
}

/// On-device face tracking plus MediaPipe's six-class semantic segmentation.
/// The face-skin class is used instead of geometric face/oval masks.
class FaceFilterService {
  FaceFilterService()
      : _detector = FaceDetector(
          options: FaceDetectorOptions(
            performanceMode: FaceDetectorMode.fast,
            enableLandmarks: true,
            enableClassification: false,
            enableTracking: true,
            minFaceSize: 0.15,
          ),
        );

  final FaceDetector _detector;
  Future<mp.FaceDetector>? _segmenterFuture;
  bool _processing = false;
  bool _closed = false;

  Future<FaceDetectionFrame?> process(
    CameraImage image,
    CameraDescription camera,
    DeviceOrientation deviceOrientation, {
    bool includeSkinMask = false,
  }) async {
    if (_closed || _processing || image.planes.isEmpty) return null;
    _processing = true;
    try {
      const orientations = <DeviceOrientation, int>{
        DeviceOrientation.portraitUp: 0,
        DeviceOrientation.landscapeLeft: 90,
        DeviceOrientation.portraitDown: 180,
        DeviceOrientation.landscapeRight: 270,
      };
      final compensation = orientations[deviceOrientation];
      if (compensation == null) return null;
      final rotationDegrees = camera.lensDirection == CameraLensDirection.front
          ? (camera.sensorOrientation + compensation) % 360
          : (camera.sensorOrientation - compensation + 360) % 360;
      final rotation = InputImageRotationValue.fromRawValue(rotationDegrees);
      if (rotation == null) return null;
      final format = InputImageFormatValue.fromRawValue(image.format.raw);
      if (format == null || image.planes.length != 1) return null;

      final plane = image.planes.first;
      final input = InputImage.fromBytes(
        bytes: plane.bytes,
        metadata: InputImageMetadata(
          size: Size(image.width.toDouble(), image.height.toDouble()),
          rotation: rotation,
          format: format,
          bytesPerRow: plane.bytesPerRow,
        ),
      );
      final faces = await _detector.processImage(input);
      final quarterTurn = rotation == InputImageRotation.rotation90deg ||
          rotation == InputImageRotation.rotation270deg;
      final imageSize = quarterTurn
          ? Size(image.height.toDouble(), image.width.toDouble())
          : Size(image.width.toDouble(), image.height.toDouble());

      ui.Image? skinMask;
      if (includeSkinMask) {
        try {
          final jpeg = _cameraFrameToJpeg(image, rotationDegrees);
          if (jpeg != null) {
            final segmenter = await (_segmenterFuture ??=
                mp.FaceDetector.create(
              withSegmentation: true,
              segmentationConfig: mp.SegmentationConfig(
                model: mp.SegmentationModel.multiclass,
              ),
            ));
            final result = await segmenter.getSegmentationMask(jpeg);
            if (result is mp.MulticlassSegmentationMask) {
              skinMask = await _makeAlphaMask(
                result.faceSkinMask,
                result.width,
                result.height,
              );
            }
          }
        } catch (_) {
          // Segmentation may skip a transient frame; face tracking continues.
        }
      }

      return FaceDetectionFrame(
        faces: faces,
        imageSize: imageSize,
        skinMask: skinMask,
      );
    } catch (_) {
      // A malformed or temporarily unavailable camera frame must not interrupt capture.
      return null;
    } finally {
      _processing = false;
    }
  }

  Uint8List? _cameraFrameToJpeg(CameraImage frame, int rotationDegrees) {
    final plane = frame.planes.first;
    final bytes = plane.bytes;
    final rowStride = plane.bytesPerRow;
    final isBgra = frame.format.group == ImageFormatGroup.bgra8888;
    final outWidth = frame.width > 480 ? 480 : frame.width;
    final outHeight = (frame.height * outWidth / frame.width).round();
    final rgb = img.Image(width: outWidth, height: outHeight);

    for (var y = 0; y < outHeight; y++) {
      final sy = (y * frame.height / outHeight).floor();
      for (var x = 0; x < outWidth; x++) {
        final sx = (x * frame.width / outWidth).floor();
        int red, green, blue;
        if (isBgra) {
          final offset = sy * rowStride + sx * 4;
          if (offset + 2 >= bytes.length) return null;
          blue = bytes[offset];
          green = bytes[offset + 1];
          red = bytes[offset + 2];
        } else {
          final yIndex = sy * rowStride + sx;
          final uvIndex = rowStride * frame.height +
              (sy >> 1) * rowStride + (sx & ~1);
          if (yIndex >= bytes.length || uvIndex + 1 >= bytes.length) return null;
          final luminance = bytes[yIndex] - 16;
          final v = bytes[uvIndex] - 128;
          final u = bytes[uvIndex + 1] - 128;
          final yy = luminance < 0 ? 0 : luminance;
          red = ((298 * yy + 409 * v + 128) >> 8).clamp(0, 255);
          green = ((298 * yy - 100 * u - 208 * v + 128) >> 8).clamp(0, 255);
          blue = ((298 * yy + 516 * u + 128) >> 8).clamp(0, 255);
        }
        rgb.setPixelRgb(x, y, red, green, blue);
      }
    }

    final oriented = rotationDegrees == 0
        ? rgb
        : img.copyRotate(rgb, angle: rotationDegrees);
    return Uint8List.fromList(img.encodeJpg(oriented, quality: 78));
  }

  Future<ui.Image> _makeAlphaMask(
    Float32List probabilities,
    int width,
    int height,
  ) {
    final rgba = Uint8List(width * height * 4);
    final count = width * height;
    if (probabilities.length < count) {
      throw StateError('Invalid face-skin segmentation mask dimensions.');
    }
    for (var i = 0; i < count; i++) {
      final alpha = (probabilities[i].clamp(0.0, 1.0) * 255).round();
      final offset = i * 4;
      rgba[offset] = 255;
      rgba[offset + 1] = 255;
      rgba[offset + 2] = 255;
      rgba[offset + 3] = alpha;
    }
    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      rgba,
      width,
      height,
      ui.PixelFormat.rgba8888,
      completer.complete,
    );
    return completer.future;
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await _detector.close();
    final segmenterFuture = _segmenterFuture;
    if (segmenterFuture != null) {
      final segmenter = await segmenterFuture;
      await segmenter.dispose();
    }
  }
}
