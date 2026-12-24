import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../presentation/gallery/gallery_screen.dart';
import '../../presentation/review/review_screen.dart';
import '../../presentation/settings/settings_screen.dart';
import '../../services/media_service.dart';

import 'widgets/countdown_overlay.dart';
import 'widgets/fps_counter.dart';
import 'widgets/recording_indicator.dart';
import 'widgets/resolution_selector.dart';

class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key});

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen>
    with WidgetsBindingObserver {
  CameraController? _controller;
  List<CameraDescription> _cameras = [];
  bool _isInitializing = true;
  bool _isRecording = false;
  bool _isCapturing = false;
  bool _isFrontCamera = false;
  int _countdownValue = 0;
  Timer? _recordingTimer;
  DateTime? _recordingStartTime;
  Duration _recordingDuration = Duration.zero;
  ResolutionPreset _resolution = ResolutionPreset.high;
  String? _errorMessage;
  int _countdownSeconds = 3;
  bool _countdownCancelled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_loadPreferences());
    unawaited(_initializeCamera());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _recordingTimer?.cancel();
    final controller = _controller;
    _controller = null;
    if (controller != null) {
      unawaited(controller.dispose());
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      unawaited(_releaseCameraForLifecycle());
    } else if (state == AppLifecycleState.resumed) {
      unawaited(_initializeCamera());
    }
  }

  Future<void> _releaseCameraForLifecycle() async {
    _recordingTimer?.cancel();
    _recordingTimer = null;
    final oldController = _controller;
    _controller = null;

    if (mounted) {
      setState(() {
        _isRecording = false;
        _recordingStartTime = null;
        _recordingDuration = Duration.zero;
        _isInitializing = true;
      });
    }

    if (oldController == null) return;
    try {
      if (oldController.value.isRecordingVideo) {
        await oldController.stopVideoRecording();
      }
    } catch (_) {
      // The camera may already have stopped while the app entered background.
    } finally {
      await oldController.dispose();
    }
  }

  Future<void> _initializeCamera() async {
    if (!mounted) return;
    setState(() {
      _isInitializing = true;
      _errorMessage = null;
    });

    CameraController? candidate;
    try {
      final cameraStatus = await Permission.camera.request();
      if (!cameraStatus.isGranted) {
        _setError('Camera permission denied. Enable it in system settings.');
        return;
      }

      final microphoneStatus = await Permission.microphone.request();
      if (!microphoneStatus.isGranted) {
        _setError('Microphone permission denied. Enable it to record audio.');
        return;
      }

      _cameras = await availableCameras();
      if (_cameras.isEmpty) {
        _setError('No cameras are available on this device.');
        return;
      }

      final desiredLens = _isFrontCamera
          ? CameraLensDirection.front
          : CameraLensDirection.back;
      final matching = _cameras.where((c) => c.lensDirection == desiredLens);
      final camera = matching.isNotEmpty ? matching.first : _cameras.first;

      candidate = CameraController(
        camera,
        _resolution,
        enableAudio: true,
      );
      await candidate.initialize();

      if (!mounted) {
        await candidate.dispose();
        return;
      }

      final previous = _controller;
      setState(() {
        _controller = candidate;
        _isInitializing = false;
      });
      if (previous != null && previous != candidate) {
        await previous.dispose();
      }
    } catch (error) {
      if (candidate != null) {
        await candidate.dispose();
      }
      _setError('Camera initialization failed: $error');
    }
  }

  void _setError(String message) {
    if (!mounted) return;
    setState(() {
      _errorMessage = message;
      _isInitializing = false;
    });
  }

  Future<void> _switchCamera() async {
    if (_isRecording || _isInitializing || _isCapturing) return;
    _isFrontCamera = !_isFrontCamera;
    await _replaceCamera();
  }

  Future<void> _changeResolution(ResolutionPreset preset) async {
    if (_isRecording || _isInitializing || _isCapturing ||
        preset == _resolution) {
      return;
    }
    _resolution = preset;
    await _replaceCamera();
  }

  Future<void> _replaceCamera() async {
    final old = _controller;
    _controller = null;
    if (old != null) await old.dispose();
    if (mounted) await _initializeCamera();
  }

  Future<void> _loadPreferences() async {
    final preferences = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => _countdownSeconds = preferences.getInt('camera_countdown_seconds') ?? 3);
  }

  Future<void> _startCountdownAndCapture() async {
    if (_controller == null || _isRecording || _isCapturing ||
        _countdownValue > 0) {
      return;
    }
    if (_countdownSeconds <= 0) {
      await _capturePhoto();
      return;
    }

    _countdownCancelled = false;
    for (var value = _countdownSeconds; value > 0; value--) {
      if (!mounted || _countdownCancelled) break;
      setState(() => _countdownValue = value);
      await Future<void>.delayed(const Duration(seconds: 1));
    }
    if (!mounted) return;
    final cancelled = _countdownCancelled;
    setState(() => _countdownValue = 0);
    if (!cancelled) await _capturePhoto();
  }

  void _cancelCountdown() {
    if (_countdownValue == 0) return;
    _countdownCancelled = true;
    setState(() => _countdownValue = 0);
  }

  Future<void> _openGallery() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const GalleryScreen()),
    );
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
    );
    await _loadPreferences();
  }

  Future<void> _capturePhoto() async {
    final controller = _controller;
    if (controller == null ||
        !controller.value.isInitialized ||
        _isCapturing ||
        _isRecording) {
      return;
    }

    setState(() => _isCapturing = true);
    try {
      final file = await controller.takePicture();
      await MediaService.importCapture(file.path, isVideo: false);
      _showSnack('Photo saved in CamStory Gallery');
    } catch (error) {
      _showSnack('Photo capture failed: $error');
    } finally {
      if (mounted) setState(() => _isCapturing = false);
    }
  }

  Future<void> _startRecording() async {
    final controller = _controller;
    if (controller == null ||
        !controller.value.isInitialized ||
        _isRecording ||
        _isCapturing) {
      return;
    }

    try {
      await controller.startVideoRecording();
      if (!mounted) {
        await controller.stopVideoRecording();
        return;
      }
      setState(() {
        _isRecording = true;
        _recordingDuration = Duration.zero;
        _recordingStartTime = DateTime.now();
      });
      _recordingTimer?.cancel();
      _recordingTimer = Timer.periodic(
        const Duration(milliseconds: 250),
        (_) {
          final started = _recordingStartTime;
          if (!mounted || started == null) return;
          setState(() {
            _recordingDuration = DateTime.now().difference(started);
          });
        },
      );
    } catch (error) {
      _showSnack('Recording could not start: $error');
    }
  }

  Future<void> _stopRecording({bool silent = false}) async {
    final controller = _controller;
    if (controller == null || !_isRecording) return;

    _recordingTimer?.cancel();
    _recordingTimer = null;
    try {
      final file = await controller.stopVideoRecording();
      await MediaService.importCapture(file.path, isVideo: true);
      if (!mounted) return;
      setState(() {
        _isRecording = false;
        _recordingDuration = Duration.zero;
        _recordingStartTime = null;
      });
      if (!silent) _showSnack('Video saved in CamStory Gallery');
    } catch (error) {
      if (mounted) {
        setState(() {
          _isRecording = false;
          _recordingStartTime = null;
        });
      }
      if (!silent) _showSnack('Recording could not stop: $error');
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(child: _buildBody()),
    );
  }

  Widget _buildBody() {
    if (_isInitializing) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('Initializing camera...'),
          ],
        ),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 56, color: Colors.red),
              const SizedBox(height: 16),
              Text(_errorMessage!, textAlign: TextAlign.center),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () => unawaited(_initializeCamera()),
                child: const Text('Retry'),
              ),
              TextButton(
                onPressed: openAppSettings,
                child: const Text('Open app settings'),
              ),
            ],
          ),
        ),
      );
    }

    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return const Center(child: Text('Camera not ready'));
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        Center(
          child: AspectRatio(
            aspectRatio: controller.value.aspectRatio,
            child: CameraPreview(controller),
          ),
        ),
        const Positioned(top: 8, left: 8, child: FpsCounter()),
        if (_countdownValue > 0)
          GestureDetector(
            onTap: _cancelCountdown,
            child: CountdownOverlay(value: _countdownValue),
          ),
        if (_isRecording)
          Positioned(
            top: 8,
            right: 8,
            child: RecordingIndicator(duration: _recordingDuration),
          ),
        Positioned(
          top: 4,
          right: 4,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Gallery',
                onPressed: _isRecording ? null : () => unawaited(_openGallery()),
                icon: const Icon(Icons.photo_library_outlined, color: Colors.white),
              ),
              IconButton(
                tooltip: 'Settings',
                onPressed: _isRecording ? null : () => unawaited(_openSettings()),
                icon: const Icon(Icons.settings_outlined, color: Colors.white),
              ),
              IconButton(
                tooltip: 'Switch camera',
                onPressed: _isRecording || _isInitializing
                    ? null
                    : () => unawaited(_switchCamera()),
                icon: const Icon(Icons.cameraswitch, color: Colors.white),
              ),
            ],
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 24,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!_isRecording)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: ResolutionSelector(
                    current: _resolution,
                    onChanged: (value) => unawaited(_changeResolution(value)),
                  ),
                ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _RoundButton(
                    icon: Icons.timer,
                    label: _countdownSeconds == 0 ? 'Off' : '${_countdownSeconds}s',
                    onTap: _isRecording || _isCapturing
                        ? null
                        : () => unawaited(_startCountdownAndCapture()),
                  ),
                  _CaptureButton(
                    isRecording: _isRecording,
                    onTap: _isRecording
                        ? () => unawaited(_stopRecording())
                        : () => unawaited(_startRecording()),
                  ),
                  _RoundButton(
                    icon: Icons.photo_camera,
                    label: 'Photo',
                    onTap: _isRecording || _isCapturing
                        ? null
                        : () => unawaited(_capturePhoto()),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CaptureButton extends StatelessWidget {
  const _CaptureButton({required this.isRecording, required this.onTap});

  final bool isRecording;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 80,
        height: 80,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 4),
        ),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          margin: isRecording ? const EdgeInsets.all(16) : EdgeInsets.zero,
          decoration: BoxDecoration(
            shape: isRecording ? BoxShape.rectangle : BoxShape.circle,
            borderRadius: isRecording ? BorderRadius.circular(8) : null,
            color: isRecording ? Colors.red : Colors.white,
          ),
        ),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onTap == null ? 0.4 : 1,
      child: GestureDetector(
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(
                color: Colors.black54,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: Colors.white),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: const TextStyle(color: Colors.white, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}
