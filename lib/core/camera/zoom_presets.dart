/// Zoom helpers shared by the camera UI and unit tests.
class ZoomPresets {
  ZoomPresets._();

  static const List<double> standard = <double>[1.0, 2.0, 3.0, 5.0];

  /// Returns only fixed zoom buttons that the active camera can actually use.
  static List<double> supported(double minZoom, double maxZoom) {
    if (!minZoom.isFinite ||
        !maxZoom.isFinite ||
        minZoom <= 0 ||
        maxZoom < minZoom) {
      return const <double>[];
    }
    return standard
        .where((zoom) => zoom >= minZoom && zoom <= maxZoom)
        .toList(growable: false);
  }

  /// Clamps a requested zoom to the camera's reported capability range.
  /// Product zoom ceiling: 5x for selfie, 10x for rear camera.
  /// The physical camera limit may be lower and always takes precedence.
  static double capForLens(double hardwareMax, {required bool frontCamera}) {
    if (!hardwareMax.isFinite || hardwareMax < 1.0) return 1.0;
    final productCap = frontCamera ? 5.0 : 10.0;
    return hardwareMax < productCap ? hardwareMax : productCap;
  }

  static double clamp(double requested, double minZoom, double maxZoom) {
    if (!requested.isFinite ||
        !minZoom.isFinite ||
        !maxZoom.isFinite ||
        minZoom <= 0 ||
        maxZoom < minZoom) {
      return 1.0;
    }
    return requested.clamp(minZoom, maxZoom).toDouble();
  }
}
