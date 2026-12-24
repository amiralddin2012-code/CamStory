import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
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
  bool? _detectorHasSegmentation;
  DateTime? _lastSegmentationAt;

  Future<mp.FaceDetector> _detectorFor(
    CameraDescription camera, {
    required bool withSegmentation,
  }) async {
    if (_detectorFuture != null &&
        _detectorHasSegmentation == withSegmentation) {
      return _detectorFuture!;
    }
    final previous = _detectorFuture;
    _detectorFuture = null;
    _detectorHasSegmentation = null;
    if (previous != null) {
      await (await previous).dispose();
    }
    _detectorHasSegmentation = withSegmentation;
    return _detectorFuture = _createDetector(
      camera,
      withSegmentation: withSegmentation,
    );
  }

  Future<mp.FaceDetector> _createDetector(
    CameraDescription camera, {
    required bool withSegmentation,
  }) async {
    final model = camera.lensDirection == CameraLensDirection.front
        ? mp.FaceDetectionModel.frontCamera
        : mp.FaceDetectionModel.backCamera;
    final segmentation = withSegmentation
        ? mp.SegmentationConfig(model: mp.SegmentationModel.multiclass)
        : null;
    try {
      // Prefer LiteRT CompiledModel for GPU/NPU acceleration on supported
      // phones; the runtime keeps CPU as its fallback accelerator.
      return await mp.FaceDetector.create(
        model: model,
        enableTracking: true,
        minFacePresenceConfidence: 0.0,
        withSegmentation: withSegmentation,
        if (segmentation != null) segmentationConfig: segmentation,
        useCompiledModel: true,
      );
    } catch (error) {
      assert(() {
        // ignore: avoid_print
        print('CamStory LiteRT accelerator unavailable; using XNNPACK: $error');
        return true;
      }());
      return mp.FaceDetector.create(
        model: model,
        enableTracking: true,
        minFacePresenceConfidence: 0.0,
        withSegmentation: withSegmentation,
        if (segmentation != null) segmentationConfig: segmentation,
        useCompiledModel: false,
      );
    }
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
      final rotation = mp.rotationForFrame(
        width: image.width,
        height: image.height,
        sensorOrientation: camera.sensorOrientation,
        isFrontCamera: camera.lensDirection == CameraLensDirection.front,
        deviceOrientation: deviceOrientation,
      );
      // Keep face tracking responsive while avoiding the full-resolution
      // segmentation workload on every camera callback.
      const maxDimension = 512;
      final imageSize = mp.detectionSize(
        width: image.width,
        height: image.height,
        rotation: rotation,
        maxDim: maxDimension,
      );
      final detector = await _detectorFor(
        camera,
        withSegmentation: includeSkinMask,
      );

      List<mp.Face> faces;
      ui.Image? skinMask;
      final now = DateTime.now();
      final runSegmentation = includeSkinMask &&
          (_lastSegmentationAt == null ||
              now.difference(_lastSegmentationAt!) >=
                  const Duration(milliseconds: 280));
      if (runSegmentation) {
        _lastSegmentationAt = now;
        final preparedFrame = mp.prepareCameraFrameFromImage(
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
          skinMask = await _makeAlphaMask(mask);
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

  Future<ui.Image> _makeAlphaMask(mp.MulticlassSegmentationMask mask) {
    // The model letterboxes non-square camera frames. Crop its valid image
    // region before displaying the mask, otherwise the skin layer is stretched
    // over the face and drifts away from the underlying camera pixels.
    final valid = mp.maskValidRegion(mask);
    final width = valid.x1 - valid.x0;
    final height = valid.y1 - valid.y0;
    if (width <= 0 || height <= 0) {
      throw StateError('Invalid face-skin segmentation valid region.');
    }
    final rgba = Uint8List(width * height * 4);
    // A pixel is tinted only when Face Skin is its highest-probability class.
    // This explicitly rejects hair, body skin, clothes, background and other.
    final classMasks = List<Float32List>.generate(
      6,
      (classIndex) => mask.classMask(classIndex),
      growable: false,
    );
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final sourceIndex = (y + valid.y0) * mask.width + (x + valid.x0);
        var winningClass = 0;
        var winningProbability = classMasks[0][sourceIndex];
        for (var classIndex = 1; classIndex < 6; classIndex++) {
          final candidate = classMasks[classIndex][sourceIndex];
          if (candidate > winningProbability) {
            winningProbability = candidate;
            winningClass = classIndex;
          }
        }
        final probability = classMasks[3][sourceIndex].clamp(0.0, 1.0);
        final t = winningClass == 3
            ? ((probability - 0.16) / 0.72).clamp(0.0, 1.0).toDouble()
            : 0.0;
        // Smoothstep avoids a hard halo at the semantic class boundary.
        final alpha = t * t * (3.0 - 2.0 * t);
        final offset = (y * width + x) * 4;
        rgba[offset] = 255;
        rgba[offset + 1] = 255;
        rgba[offset + 2] = 255;
        rgba[offset + 3] = (alpha * 255).round();
      }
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
    _detectorHasSegmentation = null;
    if (detectorFuture != null) {
      final detector = await detectorFuture;
      await detector.dispose();
    }
  }
}
