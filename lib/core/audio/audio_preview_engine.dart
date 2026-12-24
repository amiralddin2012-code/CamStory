import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';

/// Plays a user-supplied or app-bundled audio file for preview.
///
/// Playback speed is a preview-only time-stretch control; this engine does not
/// mix or transform the microphone track in recorded camera videos.
class AudioPreviewEngine {
  AudioPreviewEngine() : _player = AudioPlayer();

  final AudioPlayer _player;
  bool _disposed = false;

  Future<void> initialize() async {
    _ensureActive();
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());
  }

  Future<void> playFile(String path, {double speed = 1.0}) async {
    _ensureActive();
    if (speed < 0.5 || speed > 2.0) {
      throw ArgumentError.value(speed, 'speed', 'Use a value from 0.5 to 2.0.');
    }
    await _player.setFilePath(path);
    await _player.setSpeed(speed);
    await _player.play();
  }

  Future<void> stop() async {
    if (_disposed) return;
    await _player.stop();
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await _player.dispose();
  }

  void _ensureActive() {
    if (_disposed) throw StateError('AudioPreviewEngine is disposed.');
  }
}
