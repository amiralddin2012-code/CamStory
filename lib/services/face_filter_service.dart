import 'dart:typed_data';
import 'dart:ui';

import 'package:camera/camera.dart';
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
  ) async {
    if (_closed || _processing || image.planes.isEmpty) return null;
    _processing = true;
    try {
      final rotation = InputImageRotationValue.fromRawValue(
            camera.sensorOrientation,
          ) ??
          InputImageRotation.rotation0deg;
      final format = InputImageFormatValue.fromRawValue(image.format.raw);
      if (format == null) return null;

      final builder = BytesBuilder(copy: false);
      for (final plane in image.planes) {
        builder.add(plane.bytes);
      }
      final bytes = builder.takeBytes();
      final input = InputImage.fromBytes(
        bytes: bytes,
        metadata: InputImageMetadata(
          size: Size(image.width.toDouble(), image.height.toDouble()),
          rotation: rotation,
          format: format,
          bytesPerRow: image.planes.first.bytesPerRow,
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
