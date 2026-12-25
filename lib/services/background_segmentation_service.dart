import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/services.dart';
import 'package:google_mlkit_selfie_segmentation/google_mlkit_selfie_segmentation.dart';

import '../engine/algorithms/background_math.dart';

/// Produces a soft person-alpha mask for the live camera preview.
/// Frames are processed locally on-device and throttled to protect the UI.
class BackgroundSegmentationService {
  final SelfieSegmenter _segmenter = SelfieSegmenter(
    mode: SegmenterMode.stream,
    enableRawSizeMask: false,
  );
  bool _processing = false;
  bool _closed = false;
  DateTime? _lastFrameAt;

  Future<ui.Image?> process(
    CameraImage image,
    CameraDescription camera,
    DeviceOrientation orientation,
  ) async {
    if (_closed || _processing || image.planes.isEmpty) return null;
    final now = DateTime.now();
    if (_lastFrameAt != null &&
        now.difference(_lastFrameAt!) < const Duration(milliseconds: 90)) {
      return null;
    }
    _lastFrameAt = now;
    _processing = true;
    try {
      final input = _toInputImage(image, camera, orientation);
      if (input == null) return null;
      final mask = await _segmenter.processImage(input);
      if (mask == null || mask.width <= 0 || mask.height <= 0) return null;
      final confidences = mask.confidences;
      final pixelCount = mask.width * mask.height;
      if (confidences.length < pixelCount) return null;

      final confidenceBytes = Uint8List(pixelCount);
      for (var i = 0; i < pixelCount; i++) {
        confidenceBytes[i] =
            (confidences[i].clamp(0.0, 1.0) * 255).round().toInt();
      }
      // Refine confidence edges away from the UI isolate. This suppresses
      // isolated mask noise and softens hair/shoulder boundaries before the
      // preview's backdrop blur is applied.
      final refinedMask = await compute(_refineBackgroundMask, <String, Object>{
        'mask': confidenceBytes,
        'width': mask.width,
        'height': mask.height,
      });
      final rgba = Uint8List(pixelCount * 4);
      for (var i = 0; i < pixelCount; i++) {
        final offset = i * 4;
        rgba[offset] = 255;
        rgba[offset + 1] = 255;
        rgba[offset + 2] = 255;
        rgba[offset + 3] = refinedMask[i];
      }
      final completer = Completer<ui.Image>();
      ui.decodeImageFromPixels(
        rgba,
        mask.width,
        mask.height,
        ui.PixelFormat.rgba8888,
        completer.complete,
      );
      return await completer.future;
    } catch (error) {
      assert(() {
        // ignore: avoid_print
        print('CamStory background segmentation frame skipped: $error');
        return true;
      }());
      return null;
    } finally {
      _processing = false;
    }
  }

  InputImage? _toInputImage(
    CameraImage image,
    CameraDescription camera,
    DeviceOrientation orientation,
  ) {
    final rotationDegrees = switch (orientation) {
      DeviceOrientation.portraitUp => 0,
      DeviceOrientation.landscapeLeft => 90,
      DeviceOrientation.portraitDown => 180,
      DeviceOrientation.landscapeRight => 270,
    };
    final rotation = Platform.isIOS
        ? InputImageRotationValue.fromRawValue(camera.sensorOrientation)
        : InputImageRotationValue.fromRawValue(
            camera.lensDirection == CameraLensDirection.front
                ? (camera.sensorOrientation + rotationDegrees) % 360
                : (camera.sensorOrientation - rotationDegrees + 360) % 360,
          );
    if (rotation == null) return null;

    if (Platform.isIOS) {
      if (image.planes.length != 1 ||
          image.format.group != ImageFormatGroup.bgra8888) {
        return null;
      }
      final plane = image.planes.first;
      return InputImage.fromBytes(
        bytes: plane.bytes,
        metadata: InputImageMetadata(
          size: ui.Size(image.width.toDouble(), image.height.toDouble()),
          rotation: rotation,
          format: InputImageFormat.bgra8888,
          bytesPerRow: plane.bytesPerRow,
        ),
      );
    }

    if (image.planes.length == 1) {
      final plane = image.planes.first;
      return InputImage.fromBytes(
        bytes: plane.bytes,
        metadata: InputImageMetadata(
          size: ui.Size(image.width.toDouble(), image.height.toDouble()),
          rotation: rotation,
          format: InputImageFormat.nv21,
          bytesPerRow: image.width,
        ),
      );
    }
    if (image.planes.length != 3) return null;

    final nv21 = _yuv420ToNv21(image);
    return InputImage.fromBytes(
      bytes: nv21,
      metadata: InputImageMetadata(
        size: ui.Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotation,
        format: InputImageFormat.nv21,
        bytesPerRow: image.width,
      ),
    );
  }

  Uint8List _yuv420ToNv21(CameraImage image) {
    final width = image.width;
    final height = image.height;
    final yPlane = image.planes[0];
    final uPlane = image.planes[1];
    final vPlane = image.planes[2];
    final output = Uint8List(width * height + (width * height ~/ 2));

    for (var row = 0; row < height; row++) {
      final rowStart = row * yPlane.bytesPerRow;
      for (var col = 0; col < width; col++) {
        final pixelStride = yPlane.bytesPerPixel ?? 1;
        output[row * width + col] =
            yPlane.bytes[rowStart + col * pixelStride];
      }
    }

    final chromaHeight = height ~/ 2;
    final chromaWidth = width ~/ 2;
    final uPixelStride = uPlane.bytesPerPixel ?? 1;
    final vPixelStride = vPlane.bytesPerPixel ?? 1;
    for (var row = 0; row < chromaHeight; row++) {
      for (var col = 0; col < chromaWidth; col++) {
        final uIndex = row * uPlane.bytesPerRow + col * uPixelStride;
        final vIndex = row * vPlane.bytesPerRow + col * vPixelStride;
        final offset = width * height + row * width + col * 2;
        output[offset] = vPlane.bytes[vIndex];
        output[offset + 1] = uPlane.bytes[uIndex];
      }
    }
    return output;
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    while (_processing) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    await _segmenter.close();
  }
}

Uint8List _refineBackgroundMask(Map<String, Object> input) {
  return BackgroundMath.refineMask(
    mask: input['mask']! as Uint8List,
    width: input['width']! as int,
    height: input['height']! as int,
    blurRadius: 1,
    lowThreshold: 28,
    highThreshold: 220,
  );
}
