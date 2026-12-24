import 'package:hive_flutter/hive_flutter.dart';

/// Central initialization and access point for CamStory's local Hive storage.
///
/// Boxes are opened lazily by feature repositories. Keep model-specific
/// adapters in their owning feature and register them before opening a box.
abstract final class AppStorage {
  static bool _initialized = false;

  static Future<void> initialize() async {
    if (_initialized) return;
    await Hive.initFlutter();
    _initialized = true;
  }

  static Future<Box<T>> openBox<T>(String name) async {
    if (!_initialized) {
      throw StateError(
        'AppStorage.initialize() must complete before opening a Hive box.',
      );
    }
    return Hive.openBox<T>(name);
  }

  static Future<void> close() async {
    if (!_initialized) return;
    await Hive.close();
    _initialized = false;
  }
}
