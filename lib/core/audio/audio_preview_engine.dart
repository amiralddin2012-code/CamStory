import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';

import 'audio_effect_processor.dart';

/// Plays source-file previews and an audible, DSP-processed test signal for
/// auditioning the selected voice effect before recording.
class AudioPreviewEngine {
  AudioPreviewEngine() : _player = AudioPlayer();

  final AudioPlayer _player;
  bool _disposed = false;
  File? _previewFile;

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
    await _player.stop();
    await _player.setFilePath(path);
    await _player.setSpeed(speed);
    await _player.play();
  }

  /// Generates a short voice-like reference signal, processes it through the
  /// same PCM DSP used by the export engine, then plays the resulting WAV.
  Future<void> previewEffect(String effectId) async {
    _ensureActive();
    await _player.stop();
    final samples = _makeReferenceSignal(sampleRate: 44100, seconds: 1.8);
    final processed = AudioEffectProcessor.process(
      samples,
      effectId: effectId,
      sampleRate: 44100,
      channels: 1,
    );
    final directory = await getTemporaryDirectory();
    final file = File('${directory.path}/camstory_effect_preview.wav');
    await file.writeAsBytes(_wavBytes(processed, 44100), flush: true);
    _previewFile = file;
    await _player.setFilePath(file.path);
    await _player.setVolume(0.85);
    await _player.play();
  }

  static Int16List _makeReferenceSignal({
    required int sampleRate,
    required double seconds,
  }) {
    final count = (sampleRate * seconds).round();
    final samples = Int16List(count);
    for (var i = 0; i < count; i++) {
      final t = i / sampleRate;
      final syllable = (math.sin(2 * math.pi * 3.2 * t) * 0.5 + 0.5);
      final envelope = (0.18 + 0.82 * syllable) *
          (t < 0.08 ? t / 0.08 : (t > seconds - 0.12 ? (seconds - t) / 0.12 : 1.0));
      final fundamental = math.sin(2 * math.pi * (155 + 28 * math.sin(2 * math.pi * 2.1 * t)) * t);
      final harmonic = 0.34 * math.sin(2 * math.pi * 310 * t) +
          0.18 * math.sin(2 * math.pi * 465 * t) +
          0.08 * math.sin(2 * math.pi * 930 * t);
      samples[i] = ((fundamental + harmonic) * envelope * 10500)
          .round()
          .clamp(-32768, 32767)
          .toInt();
    }
    return samples;
  }

  static Uint8List _wavBytes(Int16List samples, int sampleRate) {
    final dataLength = samples.length * 2;
    final bytes = ByteData(44 + dataLength);
    void ascii(int offset, String value) {
      for (var i = 0; i < value.length; i++) {
        bytes.setUint8(offset + i, value.codeUnitAt(i));
      }
    }
    ascii(0, 'RIFF');
    bytes.setUint32(4, 36 + dataLength, Endian.little);
    ascii(8, 'WAVE');
    ascii(12, 'fmt ');
    bytes.setUint32(16, 16, Endian.little);
    bytes.setUint16(20, 1, Endian.little);
    bytes.setUint16(22, 1, Endian.little);
    bytes.setUint32(24, sampleRate, Endian.little);
    bytes.setUint32(28, sampleRate * 2, Endian.little);
    bytes.setUint16(32, 2, Endian.little);
    bytes.setUint16(34, 16, Endian.little);
    ascii(36, 'data');
    bytes.setUint32(40, dataLength, Endian.little);
    for (var i = 0; i < samples.length; i++) {
      bytes.setInt16(44 + i * 2, samples[i], Endian.little);
    }
    return bytes.buffer.asUint8List();
  }

  Future<void> stop() async {
    if (_disposed) return;
    await _player.stop();
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await _player.dispose();
    final file = _previewFile;
    if (file != null && await file.exists()) await file.delete();
  }

  void _ensureActive() {
    if (_disposed) throw StateError('AudioPreviewEngine is disposed.');
  }
}
