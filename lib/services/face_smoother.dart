import 'package:face_detection_tflite/face_detection_tflite_native.dart' as mp;
import 'package:flutter_litert/flutter_litert.dart' show OneEuroFilter, iouLTRB;

/// Smooths face-mesh and iris coordinates with One Euro filters while matching
/// each face to its previous track by bounding-box IoU.
class FaceSmoother {
  FaceSmoother({this.enabled = true});

  bool enabled;
  static const int _maxMissedFrames = 5;
  static const double _minimumIou = 0.20;
  final List<_FaceTrack> _tracks = [];

  void reset() => _tracks.clear();

  List<mp.Face> apply(List<mp.Face> faces, double timestampSeconds) {
    if (!enabled) {
      _tracks.clear();
      return faces;
    }
    if (faces.isEmpty) {
      for (final track in _tracks) {
        track.missedFrames++;
      }
      _tracks.removeWhere((track) => track.missedFrames > _maxMissedFrames);
      return faces;
    }

    final unmatched = List<int>.generate(_tracks.length, (index) => index);
    final matched = List<int?>.filled(faces.length, null);
    for (var faceIndex = 0; faceIndex < faces.length; faceIndex++) {
      var bestIou = _minimumIou;
      var bestTrack = -1;
      for (final trackIndex in unmatched) {
        final iou = _iou(faces[faceIndex], _tracks[trackIndex]);
        if (iou > bestIou) {
          bestIou = iou;
          bestTrack = trackIndex;
        }
      }
      if (bestTrack >= 0) {
        matched[faceIndex] = bestTrack;
        unmatched.remove(bestTrack);
      }
    }

    final output = <mp.Face>[];
    for (var i = 0; i < faces.length; i++) {
      final track = matched[i] == null
          ? _FaceTrack()
          : _tracks[matched[i]!]
        ..missedFrames = 0;
      if (matched[i] == null) _tracks.add(track);
      final box = faces[i].boundingBox;
      track.lastLeft = box.left;
      track.lastTop = box.top;
      track.lastRight = box.right;
      track.lastBottom = box.bottom;
      track.hasBox = true;
      output.add(_smoothFace(faces[i], track, timestampSeconds));
    }

    for (final index in unmatched) {
      _tracks[index].missedFrames++;
    }
    _tracks.removeWhere((track) => track.missedFrames > _maxMissedFrames);
    return output;
  }

  mp.Face _smoothFace(mp.Face face, _FaceTrack track, double timestamp) {
    final mesh = face.mesh;
    if (mesh == null) return face;

    final points = <mp.Point>[];
    for (var i = 0; i < mesh.points.length; i++) {
      final point = mesh.points[i];
      final filters = track.filters.putIfAbsent(
        i,
        () => [
          OneEuroFilter(minCutoff: 1.0, beta: 0.10, dCutoff: 1.0),
          OneEuroFilter(minCutoff: 1.0, beta: 0.10, dCutoff: 1.0),
        ],
      );
      points.add(mp.Point(
        filters[0].filter(point.x, timestamp),
        filters[1].filter(point.y, timestamp),
        point.z,
      ));
    }

    final irises = <mp.Point>[];
    for (var i = 0; i < face.irisPoints.length; i++) {
      final point = face.irisPoints[i];
      final filters = track.filters.putIfAbsent(
        mesh.points.length + i,
        () => [
          OneEuroFilter(minCutoff: 1.0, beta: 0.10, dCutoff: 1.0),
          OneEuroFilter(minCutoff: 1.0, beta: 0.10, dCutoff: 1.0),
        ],
      );
      irises.add(mp.Point(
        filters[0].filter(point.x, timestamp),
        filters[1].filter(point.y, timestamp),
        point.z,
      ));
    }

    return mp.Face(
      detection: face.detectionData,
      mesh: mp.FaceMesh(points, score: mesh.score),
      irises: irises,
      blendshapeScores: face.blendshapes?.scores,
      originalSize: face.originalSize,
      trackingId: face.trackingId,
    );
  }

  double _iou(mp.Face face, _FaceTrack track) {
    final box = face.boundingBox;
    return iouLTRB(
      box.left,
      box.top,
      box.right,
      box.bottom,
      track.lastLeft,
      track.lastTop,
      track.lastRight,
      track.lastBottom,
    );
  }
}

class _FaceTrack {
  final Map<int, List<OneEuroFilter>> filters = {};
  double lastLeft = 0;
  double lastTop = 0;
  double lastRight = 0;
  double lastBottom = 0;
  bool hasBox = false;
  int missedFrames = 0;
}
