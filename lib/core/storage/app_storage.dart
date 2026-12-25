import 'package:hive_flutter/hive_flutter.dart';

/// Initializes the local Hive database before feature repositories use it.
abstract final class AppStorage {
  static bool _initialized = false;

  static Future<void> initialize() async {
    if (_initialized) return;
    await Hive.initFlutter();
    _initialized = true;
  }

  static Future<Box<T>> openBox<T>(String name) async {
    if (!_initialized) {
      throw StateError('Call AppStorage.initialize() before opening boxes.');
    }
    return Hive.openBox<T>(name);
  }

  static Future<void> close() async {
    if (!_initialized) return;
    await Hive.close();
    _initialized = false;
  }
}
