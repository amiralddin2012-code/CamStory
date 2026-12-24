import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';

/// Plays user-supplied or app-bundled audio preview files.
/// It deliberately does not claim to process or mix the camera microphone.
class AudioPreviewEngine {
  AudioPreviewEngine() : _player = AudioPlayer();

  final AudioPlayer _player;
  bool _disposed = false;

  Future<void> initialize() async {
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());
  }

  Future<void> playFile(String path) async {
    if (_disposed) throw StateError('AudioPreviewEngine is disposed.');
    await _player.setFilePath(path);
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
}
