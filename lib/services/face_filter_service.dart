import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:camera/camera.dart';
import 'package:face_detection_tflite/face_detection_tflite_native.dart' as mp;

class FaceDetectionFrame {
  const FaceDetectionFrame({
    required this.faces,
    required this.imageSize,
    this.skinMask,
  });

  final List<mp.Face> faces;
  /// Coordinate space returned by MediaPipe after rotation and maxDim scaling.
  final ui.Size imageSize;
  /// Semantic face-skin probability mask in the same upright image space.
  final ui.Image? skinMask;
}

/// Live face mesh + six-class semantic segmentation, fully on-device.
/// Uses the camera-frame APIs so YUV plane layout and rotation are handled by
/// the inference package instead of a fragile hand-built ML Kit byte buffer.
class FaceFilterService {
  Future<mp.FaceDetector>? _detectorFuture;
  bool _processing = false;
  bool _closed = false;

  Future<mp.FaceDetector> _detectorFor(CameraDescription camera) {
    return _detectorFuture ??= mp.FaceDetector.create(
      model: camera.lensDirection == CameraLensDirection.front
          ? mp.FaceDetectionModel.frontCamera
          : mp.FaceDetectionModel.backCamera,
      enableTracking: true,
      minFacePresenceConfidence: 0.0,
      withSegmentation: true,
      segmentationConfig: mp.SegmentationConfig(
        model: mp.SegmentationModel.multiclass,
      ),
    );
  }

  Future<FaceDetectionFrame?> process(
    CameraImage image,
    CameraDescription camera,
    DeviceOrientation deviceOrientation, {
    bool includeSkinMask = false,
  }) async {
    if (_closed || _processing || image.planes.isEmpty) return null;
    _processing = true;
    try {
      final rotation = rotationForFrame(
        width: image.width,
        height: image.height,
        sensorOrientation: camera.sensorOrientation,
        isFrontCamera: camera.lensDirection == CameraLensDirection.front,
        deviceOrientation: deviceOrientation,
      );
      const maxDimension = 640;
      final imageSize = detectionSize(
        width: image.width,
        height: image.height,
        rotation: rotation,
        maxDim: maxDimension,
      );
      final detector = await _detectorFor(camera);

      List<mp.Face> faces;
      ui.Image? skinMask;
      if (includeSkinMask) {
        final preparedFrame = prepareCameraFrameFromImage(
          image,
          rotation: rotation,
        );
        if (preparedFrame == null) return null;
        final result = await detector.detectFacesWithSegmentationFromCameraFrame(
          preparedFrame,
          mode: mp.FaceDetectionMode.full,
          maxDim: maxDimension,
        );
        faces = result.faces;
        final mask = result.segmentationMask;
        if (mask is mp.MulticlassSegmentationMask) {
          skinMask = await _makeAlphaMask(
            mask.faceSkinMask,
            mask.width,
            mask.height,
          );
        }
      } else {
        faces = await detector.detectFacesFromCameraImage(
          image,
          rotation: rotation,
          mode: mp.FaceDetectionMode.full,
          maxDim: maxDimension,
        );
      }

      return FaceDetectionFrame(
        faces: faces,
        imageSize: imageSize,
        skinMask: skinMask,
      );
    } catch (error, stack) {
      // A transient frame failure must not stop camera capture. Keep a useful
      // diagnostic in debug builds so unsupported device formats are visible.
      assert(() {
        // ignore: avoid_print
        print('CamStory face pipeline frame skipped: $error\n$stack');
        return true;
      }());
      return null;
    } finally {
      _processing = false;
    }
  }

  Future<ui.Image> _makeAlphaMask(
    Float32List probabilities,
    int width,
    int height,
  ) {
    final count = width * height;
    if (width <= 0 || height <= 0 || probabilities.length < count) {
      throw StateError('Invalid face-skin segmentation mask dimensions.');
    }
    final rgba = Uint8List(count * 4);
    for (var i = 0; i < count; i++) {
      final probability = probabilities[i].clamp(0.0, 1.0);
      // A soft threshold suppresses weak background bleed while preserving
      // antialiased skin boundaries from the model's probability output.
      final alpha = ((probability - 0.08) / 0.84).clamp(0.0, 1.0);
      final offset = i * 4;
      rgba[offset] = 255;
      rgba[offset + 1] = 255;
      rgba[offset + 2] = 255;
      rgba[offset + 3] = (alpha * 255).round();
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
    // Do not tear down the native inference isolate while its current frame
    // is still being processed.
    while (_processing) {
      await Future<void>.delayed(const Duration(milliseconds: 12));
    }
    final detectorFuture = _detectorFuture;
    _detectorFuture = null;
    if (detectorFuture != null) {
      final detector = await detectorFuture;
      await detector.dispose();
    }
  }
}
