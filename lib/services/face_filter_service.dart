import 'dart:ui';

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

class FaceDetectionFrame {
  const FaceDetectionFrame({required this.faces, required this.imageSize});

  final List<Face> faces;
  /// Dimensions after applying the sensor rotation supplied to ML Kit.
  final Size imageSize;
}

/// On-device face detection. Frames are processed serially to avoid building
/// up latency when the camera produces images faster than ML Kit can analyze.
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
  bool _processing = false;
  bool _closed = false;

  Future<FaceDetectionFrame?> process(
    CameraImage image,
    CameraDescription camera,
    DeviceOrientation deviceOrientation,
  ) async {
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
      if (format == null) return null;

      // NV21 (Android) and BGRA8888 (iOS) are single-plane formats here.
      // Reject unexpected multi-plane frames instead of passing malformed data.
      if (image.planes.length != 1) return null;
      final plane = image.planes.first;
      final bytes = plane.bytes;
      final input = InputImage.fromBytes(
        bytes: bytes,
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
      return FaceDetectionFrame(
        faces: faces,
        imageSize: quarterTurn
            ? Size(image.height.toDouble(), image.width.toDouble())
            : Size(image.width.toDouble(), image.height.toDouble()),
      );
    } catch (_) {
      // A malformed or temporarily unavailable camera frame should not
      // interrupt capture. The next valid frame will be analyzed normally.
      return null;
    } finally {
      _processing = false;
    }
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await _detector.close();
  }
}
