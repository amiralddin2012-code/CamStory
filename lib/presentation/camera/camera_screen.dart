import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:camera/camera.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:face_detection_tflite/face_detection_tflite_native.dart' as mp;
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path_provider/path_provider.dart';

import 'widgets/countdown_overlay.dart';
import 'widgets/fps_counter.dart';
import 'widgets/recording_indicator.dart';
import 'widgets/resolution_selector.dart';
import '../../services/media_service.dart';
import '../gallery/gallery_screen.dart';
import '../../core/effects/effect_preset.dart';
import '../effects/effect_filter.dart';
import '../../core/templates/capture_template.dart';
import '../../core/camera/zoom_presets.dart';
import '../../core/audio/audio_effect_catalog.dart';
import '../../core/audio/audio_preview_engine.dart';
import '../../core/ar/face_filter_preset.dart';
import '../../core/ar/skin_tone_preset.dart';
import '../../services/face_filter_service.dart';
import '../../services/face_smoother.dart';
import '../effects/face_filter_overlay.dart';
import '../effects/background_blur_overlay.dart';
import '../../services/background_segmentation_service.dart';
import '../templates/template_overlay.dart';
import '../settings/settings_screen.dart';

class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key});

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen>
    with WidgetsBindingObserver {
  // Keep the screen-flash ring slim; a 2 cm inset was shrinking the actual
  // camera preview dramatically on phones with limited vertical space.
  static const double _selfieFlashFrameThickness = 12.0;
  CameraController? _controller;
  List<CameraDescription> _cameras = [];
  bool _isInitializing = true;
  bool _isRecording = false;
  bool _isCapturing = false;
  bool _isFrontCamera = false;
  bool _selfieFlashEnabled = false;
  String _selfieFlashColorId = 'white';
  double _selfieFlashIntensity = 0.75;
  String _backgroundEffectId = 'off';
  int _countdownValue = 0;
  Timer? _recordingTimer;
  DateTime? _recordingStartTime;
  Duration _recordingDuration = Duration.zero;
  ResolutionPreset _resolution = ResolutionPreset.high;
  EffectPreset _activeEffect = EffectCatalog.neutral;
  CaptureTemplate _activeTemplate = TemplateCatalog.clean;
  String? _errorMessage;
  double _aspectRatio = 3 / 4;
  bool _hasManualAspectRatio = false;
  double _minZoom = 1.0;
  double _maxZoom = 1.0;
  double _currentZoom = 1.0;
  String _captureMode = 'photo';
  String _sceneMode = 'day';
  int _captureTimerSeconds = 0;
  bool _showGrid = true;
  bool _hapticsEnabled = true;
  bool _saveOriginal = false;
  int _photoQuality = 92;
  bool _recordVideoAudioEnabled = true;
  bool _soundEffectsEnabled = false;
  String _selectedAudioEffectId = 'original';
  String? _backgroundMusicPath;
  String _backgroundMusicName = '';
  String _musicMode = 'mix';
  double _microphoneGain = 1.0;
  double _musicGain = 0.35;
  bool _musicPreviewing = false;
  bool _backgroundMusicEnabled = true;
  final AudioPreviewEngine _audioPreviewEngine = AudioPreviewEngine();
  double _effectIntensity = 1.0;
  FaceFilterPreset _activeFaceFilter = FaceFilterCatalog.off;
  SkinTonePreset _activeSkinTone = SkinToneCatalog.natural;
  double _skinToneIntensity = 0.55;
  FaceFilterService? _faceFilterService;
  BackgroundSegmentationService? _backgroundSegmentationService;
  final FaceSmoother _faceSmoother = FaceSmoother();
  final Stopwatch _faceClock = Stopwatch()..start();
  List<mp.Face> _detectedFaces = const [];
  Size? _faceImageSize;
  ui.Image? _skinMaskImage;
  ui.Image? _backgroundMaskImage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_loadPreferencesAndInitialize());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_audioPreviewEngine.dispose());
    _recordingTimer?.cancel();
    final faceService = _faceFilterService;
    _faceFilterService = null;
    _skinMaskImage?.dispose();
    _skinMaskImage = null;
    _backgroundMaskImage?.dispose();
    _backgroundMaskImage = null;
    final backgroundService = _backgroundSegmentationService;
    _backgroundSegmentationService = null;
    if (backgroundService != null) unawaited(backgroundService.close());
    if (faceService != null) unawaited(faceService.close());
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

  Future<void> _loadPreferencesAndInitialize() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final videoQuality = prefs.getString('settings.videoQuality') ?? '1080p';
    var savedMusicPath = prefs.getString('settings.backgroundMusicPath');
    if (savedMusicPath != null && !await File(savedMusicPath).exists()) {
      savedMusicPath = null;
      await prefs.remove('settings.backgroundMusicPath');
      await prefs.remove('settings.backgroundMusicName');
    }
    _resolution = switch (videoQuality) {
      '720p' => ResolutionPreset.medium,
      '1440p' => ResolutionPreset.veryHigh,
      'Max' => ResolutionPreset.max,
      _ => ResolutionPreset.high,
    };
    setState(() {
      _captureTimerSeconds = prefs.getInt('settings.timer') ?? 0;
      _selfieFlashEnabled = prefs.getBool('settings.selfieFlashEnabled') ?? false;
      _selfieFlashColorId = _validSelfieFlashColor(prefs.getString('settings.selfieFlashColor'));
      _selfieFlashIntensity = (prefs.getDouble('settings.selfieFlashIntensity') ?? 0.75).clamp(0.1, 1.0).toDouble();
      _backgroundEffectId = _validBackgroundEffect(prefs.getString('settings.backgroundEffect'));
      _showGrid = prefs.getBool('settings.grid') ?? true;
      _hapticsEnabled = prefs.getBool('settings.haptics') ?? true;
      _saveOriginal = prefs.getBool('settings.saveOriginal') ?? false;
      _photoQuality = switch (prefs.getString('settings.photoQuality') ?? 'الأعلى المتاح') { 'عالية' => 84, 'متوسطة' => 72, _ => 94 };
      _recordVideoAudioEnabled = prefs.getBool('settings.videoAudioEnabled') ?? true;
      _soundEffectsEnabled = prefs.getBool('settings.soundEffectsEnabled') ?? false;
      _selectedAudioEffectId = AudioEffectCatalog.byId(prefs.getString('settings.audioEffect') ?? 'original').id;
      _backgroundMusicPath = savedMusicPath;
      _backgroundMusicName = prefs.getString('settings.backgroundMusicName') ?? '';
      _backgroundMusicEnabled = prefs.getBool('settings.backgroundMusicEnabled') ?? true;
      _musicMode = prefs.getString('settings.musicMode') == 'replace' ? 'replace' : 'mix';
      _microphoneGain = (prefs.getDouble('settings.microphoneGain') ?? 1.0).clamp(0.0, 2.0).toDouble();
      _musicGain = (prefs.getDouble('settings.musicGain') ?? 0.35).clamp(0.0, 2.0).toDouble();
      _effectIntensity = (prefs.getDouble('settings.effectIntensity') ?? 1.0).clamp(0.0, 1.0).toDouble();
      _activeEffect = EffectCatalog.byId(prefs.getString('settings.activeEffect') ?? 'neutral');
      _activeTemplate = TemplateCatalog.byId(prefs.getString('settings.activeTemplate') ?? 'clean');
      _activeFaceFilter = FaceFilterCatalog.byId(prefs.getString('settings.faceFilter') ?? 'off');
      _activeSkinTone = SkinToneCatalog.byId(prefs.getString('settings.skinTone') ?? 'off');
      _skinToneIntensity = (prefs.getDouble('settings.skinToneIntensity') ?? 0.55).clamp(0.0, 1.0).toDouble();
    });
    await _initializeCamera();
  }

  Future<void> _refreshPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final videoQuality = prefs.getString('settings.videoQuality') ?? '1080p';
    final nextResolution = switch (videoQuality) {
      '720p' => ResolutionPreset.medium,
      '1440p' => ResolutionPreset.veryHigh,
      'Max' => ResolutionPreset.max,
      _ => ResolutionPreset.high,
    };
    var savedMusicPath = prefs.getString('settings.backgroundMusicPath');
    if (savedMusicPath != null && !await File(savedMusicPath).exists()) {
      savedMusicPath = null;
      await prefs.remove('settings.backgroundMusicPath');
      await prefs.remove('settings.backgroundMusicName');
    }
    setState(() {
      _captureTimerSeconds = prefs.getInt('settings.timer') ?? 0;
      _selfieFlashEnabled = prefs.getBool('settings.selfieFlashEnabled') ?? false;
      _selfieFlashColorId = _validSelfieFlashColor(prefs.getString('settings.selfieFlashColor'));
      _selfieFlashIntensity = (prefs.getDouble('settings.selfieFlashIntensity') ?? 0.75).clamp(0.1, 1.0).toDouble();
      _backgroundEffectId = _validBackgroundEffect(prefs.getString('settings.backgroundEffect'));
      _showGrid = prefs.getBool('settings.grid') ?? true;
      _hapticsEnabled = prefs.getBool('settings.haptics') ?? true;
      _saveOriginal = prefs.getBool('settings.saveOriginal') ?? false;
      _photoQuality = switch (prefs.getString('settings.photoQuality') ?? 'الأعلى المتاح') { 'عالية' => 84, 'متوسطة' => 72, _ => 94 };
      _recordVideoAudioEnabled = prefs.getBool('settings.videoAudioEnabled') ?? true;
      _soundEffectsEnabled = prefs.getBool('settings.soundEffectsEnabled') ?? false;
      _selectedAudioEffectId = AudioEffectCatalog.byId(
        prefs.getString('settings.audioEffect') ?? 'original',
      ).id;
      _backgroundMusicPath = savedMusicPath;
      _backgroundMusicName = prefs.getString('settings.backgroundMusicName') ?? '';
      _backgroundMusicEnabled = prefs.getBool('settings.backgroundMusicEnabled') ?? true;
      _musicMode = prefs.getString('settings.musicMode') == 'replace' ? 'replace' : 'mix';
      _microphoneGain = (prefs.getDouble('settings.microphoneGain') ?? 1.0).clamp(0.0, 2.0).toDouble();
      _musicGain = (prefs.getDouble('settings.musicGain') ?? 0.35).clamp(0.0, 2.0).toDouble();
      _effectIntensity = (prefs.getDouble('settings.effectIntensity') ?? 1.0).clamp(0.0, 1.0).toDouble();
      _activeEffect = EffectCatalog.byId(prefs.getString('settings.activeEffect') ?? 'neutral');
      _activeTemplate = TemplateCatalog.byId(prefs.getString('settings.activeTemplate') ?? 'clean');
      _activeFaceFilter = FaceFilterCatalog.byId(prefs.getString('settings.faceFilter') ?? 'off');
      _activeSkinTone = SkinToneCatalog.byId(prefs.getString('settings.skinTone') ?? 'off');
      _skinToneIntensity = (prefs.getDouble('settings.skinToneIntensity') ?? 0.55).clamp(0.0, 1.0).toDouble();
    });
    if (nextResolution != _resolution) {
      _resolution = nextResolution;
      await _replaceCamera();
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
        final capture = await oldController.stopVideoRecording();
        await MediaService.importCapture(
          capture.path,
          isVideo: true,
          audioEffectId: _soundEffectsEnabled ? _selectedAudioEffectId : 'original',
          backgroundMusicPath: _backgroundMusicEnabled ? _backgroundMusicPath : null,
          musicMode: _musicMode,
          microphoneGain: _microphoneGain,
          musicGain: _musicGain,
        );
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

      if (_recordVideoAudioEnabled) {
        final microphoneStatus = await Permission.microphone.request();
        if (!microphoneStatus.isGranted) {
          _recordVideoAudioEnabled = false;
          final prefs = await SharedPreferences.getInstance();
          await prefs.setBool('settings.videoAudioEnabled', false);
          if (mounted) _showSnack('تم تشغيل الكاميرا بصمت لأن إذن الميكروفون غير متاح.');
        }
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
        enableAudio: _recordVideoAudioEnabled,
        imageFormatGroup: defaultTargetPlatform == TargetPlatform.iOS
            ? ImageFormatGroup.bgra8888
            : ImageFormatGroup.yuv420,
      );
      try {
        await candidate.initialize();
      } on CameraException catch (error) {
        final unsupportedCombination =
            error.description?.contains('No supported surface combination') == true ||
            error.description?.contains('IllegalArgumentException') == true;
        if (!unsupportedCombination || _resolution == ResolutionPreset.low) rethrow;
        // Some Android camera devices reject the requested preview/JPEG
        // surface combination at HD sizes. Retry with a conservative stream.
        await candidate.dispose();
        candidate = CameraController(
          camera,
          ResolutionPreset.low,
          enableAudio: _recordVideoAudioEnabled,
          imageFormatGroup: defaultTargetPlatform == TargetPlatform.iOS
              ? ImageFormatGroup.bgra8888
              : ImageFormatGroup.yuv420,
        );
        await candidate.initialize();
        _resolution = ResolutionPreset.low;
        if (mounted) {
          _showSnack('تم تشغيل الكاميرا بدقة متوافقة مع الجهاز لتجنب تعارض أسطح التصوير.');
        }
      }
      final previewSize = candidate.value.previewSize;
      final cameraOrientation = candidate.value.deviceOrientation;
      final isPortraitCamera = cameraOrientation == DeviceOrientation.portraitUp ||
          cameraOrientation == DeviceOrientation.portraitDown;
      final nativePreviewRatio = previewSize == null
          ? null
          : isPortraitCamera
              ? previewSize.height / previewSize.width
              : previewSize.width / previewSize.height;
      var minZoom = 1.0;
      var maxZoom = 1.0;
      try {
        minZoom = await candidate.getMinZoomLevel();
        maxZoom = await candidate.getMaxZoomLevel();
        if (!minZoom.isFinite || !maxZoom.isFinite || maxZoom < minZoom) {
          minZoom = 1.0;
          maxZoom = 1.0;
        }
      } catch (_) {
        // Some camera implementations do not expose zoom capabilities.
      }
      final initialZoom = ZoomPresets.clamp(1.0, minZoom, maxZoom);
      try {
        await candidate.setZoomLevel(initialZoom);
      } catch (_) {
        // Keep the camera usable even if hardware zoom initialization fails.
      }

      if (!mounted) {
        await candidate.dispose();
        return;
      }

      final previous = _controller;
      setState(() {
        _controller = candidate;
        _minZoom = minZoom;
        _maxZoom = maxZoom;
        _currentZoom = initialZoom;
        if (!_hasManualAspectRatio && nativePreviewRatio != null &&
            nativePreviewRatio.isFinite && nativePreviewRatio > 0) {
          _aspectRatio = nativePreviewRatio;
        }
        _isInitializing = false;
      });
      if (previous != null && previous != candidate) {
        await previous.dispose();
      }
      if (_hasActiveLiveEffects) {
        unawaited(_startFaceDetection(candidate, camera));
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
    final oldFaceService = _faceFilterService;
    _faceFilterService = null;
    final oldBackgroundService = _backgroundSegmentationService;
    _backgroundSegmentationService = null;
    _backgroundMaskImage?.dispose();
    _backgroundMaskImage = null;
    if (old != null) await old.dispose();
    if (oldFaceService != null) await oldFaceService.close();
    if (oldBackgroundService != null) await oldBackgroundService.close();
    _faceSmoother.reset();
    if (mounted) await _initializeCamera();
  }

  Future<void> _setVideoAudioEnabled(bool enabled) async {
    if (_isRecording || _isCapturing || enabled == _recordVideoAudioEnabled) return;
    if (enabled) {
      final status = await Permission.microphone.request();
      if (!status.isGranted) {
        _showSnack('يلزم السماح باستخدام الميكروفون لتسجيل صوت الفيديو.');
        return;
      }
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('settings.videoAudioEnabled', enabled);
    if (!mounted) return;
    setState(() => _recordVideoAudioEnabled = enabled);
    await _replaceCamera();
  }

  Future<void> _setSoundEffectsEnabled(bool enabled) async {
    if (_isRecording || _isCapturing) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('settings.soundEffectsEnabled', enabled);
    if (!mounted) return;
    setState(() => _soundEffectsEnabled = enabled);
  }

  Future<void> _playSelectionFeedback() async {
    if (_hapticsEnabled) await HapticFeedback.selectionClick();
    if (_soundEffectsEnabled) await SystemSound.play(SystemSoundType.click);
  }

  Future<void> _selectVisualEffect(EffectPreset preset) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('settings.activeEffect', preset.id);
    if (!mounted) return;
    setState(() => _activeEffect = preset);
    await _playSelectionFeedback();
  }

  Future<void> _selectCaptureTemplate(CaptureTemplate template) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('settings.activeTemplate', template.id);
    if (!mounted) return;
    setState(() => _activeTemplate = template);
    await _playSelectionFeedback();
  }

  static String _validSelfieFlashColor(String? value) =>
      const {'white', 'yellow', 'blue', 'cyan', 'rainbow'}.contains(value)
          ? value!
          : 'white';

  Color get _selfieFlashColor => switch (_selfieFlashColorId) {
    'yellow' => const Color(0xFFFFD76A),
    'blue' => const Color(0xFF69A9FF),
    'cyan' => const Color(0xFF62F3F2),
    _ => Colors.white,
  };

  Future<void> _setSelfieFlash(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('settings.selfieFlashEnabled', enabled);
    if (!mounted) return;
    setState(() => _selfieFlashEnabled = enabled);
  }

  Future<void> _setSelfieFlashIntensity(double value) async {
    final intensity = value.clamp(0.1, 1.0).toDouble();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('settings.selfieFlashIntensity', intensity);
    if (!mounted) return;
    setState(() => _selfieFlashIntensity = intensity);
  }

  Future<void> _setSelfieFlashColor(String colorId) async {
    final safeColor = _validSelfieFlashColor(colorId);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('settings.selfieFlashColor', safeColor);
    if (!mounted) return;
    setState(() => _selfieFlashColorId = safeColor);
    await _playSelectionFeedback();
  }

  Widget _buildSelfieFlashControls() {
    if (!_isFrontCamera) return const SizedBox.shrink();
    const options = <(String, String, Color)>[
      ('white', 'أبيض', Colors.white),
      ('yellow', 'أصفر', Color(0xFFFFD76A)),
      ('blue', 'أزرق', Color(0xFF69A9FF)),
      ('cyan', 'سماوي', Color(0xFF62F3F2)),
      ('rainbow', 'سناب', Color(0xFFB68CFF)),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwitchListTile(
          dense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 8),
          value: _selfieFlashEnabled,
          title: const Text('فلاش السيلفي المحيطي', style: TextStyle(color: Colors.white, fontSize: 12)),
          subtitle: const Text('إضاءة شاشة حول نافذة المعاينة الأمامية', style: TextStyle(color: Colors.white54, fontSize: 10)),
          onChanged: _isRecording || _isCapturing ? null : (value) => unawaited(_setSelfieFlash(value)),
        ),
        if (_selfieFlashEnabled) ...[
          Row(children: [
            const Text('شدة الإضاءة', style: TextStyle(color: Colors.white70, fontSize: 10)),
            Expanded(child: Slider(
              value: _selfieFlashIntensity,
              min: 0.1,
              max: 1.0,
              divisions: 18,
              onChanged: _isRecording || _isCapturing ? null : (value) => setState(() => _selfieFlashIntensity = value),
              onChangeEnd: _setSelfieFlashIntensity,
            )),
            Text('${(_selfieFlashIntensity * 100).round()}%', style: const TextStyle(color: Colors.white70, fontSize: 10)),
          ]),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: options.map((option) => ChoiceChip(
              avatar: CircleAvatar(
                radius: 7,
                backgroundColor: option.$3,
                child: option.$1 == 'rainbow'
                    ? const Icon(Icons.auto_awesome, size: 10, color: Colors.white)
                    : null,
              ),
              label: Text(option.$2),
              selected: _selfieFlashColorId == option.$1,
              onSelected: _isRecording || _isCapturing
                  ? null
                  : (_) => unawaited(_setSelfieFlashColor(option.$1)),
              visualDensity: VisualDensity.compact,
              labelStyle: const TextStyle(color: Colors.white, fontSize: 10),
              backgroundColor: const Color(0xFF20232D),
              selectedColor: const Color(0xFF6846D9),
              side: BorderSide.none,
            )).toList(),
          ),
        ],
      ],
    );
  }

  bool get _hasActiveFaceEffects =>
      _activeFaceFilter.id != 'off' || _activeSkinTone.id != 'off';

  bool get _hasActiveLiveEffects =>
      _hasActiveFaceEffects || _backgroundEffectId != 'off';

  static String _validBackgroundEffect(String? value) =>
      const {'off', 'soft', 'strong'}.contains(value) ? value! : 'off';

  Future<void> _selectBackgroundEffect(String effectId) async {
    if (_isRecording || _isCapturing) return;
    final safeId = _validBackgroundEffect(effectId);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('settings.backgroundEffect', safeId);
    if (!mounted) return;
    final previousMask = safeId == 'off' ? _backgroundMaskImage : null;
    setState(() {
      _backgroundEffectId = safeId;
      if (safeId == 'off') _backgroundMaskImage = null;
    });
    previousMask?.dispose();
    if (safeId == 'off') {
      final oldService = _backgroundSegmentationService;
      _backgroundSegmentationService = null;
      if (oldService != null) await oldService.close();
    }
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (_hasActiveLiveEffects) {
      await _startFaceDetection(controller, controller.description);
    } else {
      await _stopFaceDetection(controller);
    }
    await _playSelectionFeedback();
  }

  Widget _buildBackgroundEffectPicker() {
    const options = <(String, String, IconData)>[
      ('off', 'إيقاف', Icons.block),
      ('soft', 'ضباب خفيف', Icons.blur_on),
      ('strong', 'ضباب قوي', Icons.blur_circular),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsetsDirectional.only(start: 8, bottom: 3),
          child: Text('عزل الخلفية', style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w600)),
        ),
        Wrap(
          spacing: 5,
          children: options.map((option) => ChoiceChip(
            avatar: Icon(option.$3, size: 14, color: Colors.white70),
            label: Text(option.$2),
            selected: _backgroundEffectId == option.$1,
            onSelected: _isRecording || _isCapturing
                ? null
                : (_) => unawaited(_selectBackgroundEffect(option.$1)),
            visualDensity: VisualDensity.compact,
            labelStyle: const TextStyle(color: Colors.white, fontSize: 10),
            backgroundColor: const Color(0xFF20232D),
            selectedColor: const Color(0xFF6846D9),
            side: BorderSide.none,
          )).toList(),
        ),
        if (_backgroundEffectId != 'off')
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text(
              _backgroundMaskImage == null
                  ? 'جارٍ فصل الشخص عن الخلفية…'
                  : 'عزل محلي مباشر • التأثير ظاهر في المعاينة فقط حالياً',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white54, fontSize: 9),
            ),
          ),
      ],
    );
  }

  Future<void> _selectFaceFilter(FaceFilterPreset preset) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('settings.faceFilter', preset.id);
    if (!mounted) return;
    final previousMask = _skinMaskImage;
    setState(() {
      _activeFaceFilter = preset;
      _detectedFaces = const [];
      _faceImageSize = null;
      _skinMaskImage = null;
    });
    previousMask?.dispose();
    await _playSelectionFeedback();
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (!_hasActiveLiveEffects) {
      await _stopFaceDetection(controller);
    } else {
      await _startFaceDetection(controller, controller.description);
    }
  }

  Future<void> _selectSkinTone(SkinTonePreset preset) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('settings.skinTone', preset.id);
    if (!mounted) return;
    final previousMask = _skinMaskImage;
    setState(() {
      _activeSkinTone = preset;
      _detectedFaces = const [];
      _faceImageSize = null;
      _skinMaskImage = null;
    });
    previousMask?.dispose();
    await _playSelectionFeedback();
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (!_hasActiveLiveEffects) {
      await _stopFaceDetection(controller);
    } else {
      await _startFaceDetection(controller, controller.description);
    }
  }

  Future<void> _saveSkinToneIntensity(double value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('settings.skinToneIntensity', value.clamp(0.0, 1.0).toDouble());
  }

  Future<void> _startFaceDetection(
    CameraController controller,
    CameraDescription camera,
  ) async {
    if (!_hasActiveLiveEffects || !controller.value.isInitialized ||
        controller.value.isStreamingImages) return;
    try {
      await controller.startImageStream((CameraImage image) async {
        // Publish face tracking as soon as its inference completes. Do not make
        // the AR/beauty overlay wait for the separate background segmentation
        // pass on every camera frame.
        if (_hasActiveFaceEffects) {
          _faceFilterService ??= FaceFilterService();
          final frame = await _faceFilterService?.process(
            image,
            camera,
            controller.value.deviceOrientation,
            includeSkinMask: _activeSkinTone.id != 'off' ||
                _activeFaceFilter.id == 'beauty_glow',
            requireIris: _activeFaceFilter.id.startsWith('eyes_'),
          );
          if (frame != null &&
              mounted &&
              identical(_controller, controller)) {
            final previousSkinMask = _skinMaskImage;
            setState(() {
              _detectedFaces = _faceSmoother.apply(
                frame.faces,
                _faceClock.elapsedMicroseconds / 1000000.0,
              );
              _faceImageSize = frame.imageSize;
              _skinMaskImage = frame.skinMask ?? previousSkinMask;
            });
            if (frame.skinMask != null &&
                previousSkinMask != null &&
                previousSkinMask != frame.skinMask) {
              previousSkinMask.dispose();
            }
          }
        }

        // Background segmentation is intentionally published independently:
        // its slower mask must not delay face landmarks and sticker movement.
        if (_backgroundEffectId == 'off') return;
        _backgroundSegmentationService ??= BackgroundSegmentationService();
        final nextBackgroundMask =
            await _backgroundSegmentationService!.process(
          image,
          camera,
          controller.value.deviceOrientation,
        );
        if (nextBackgroundMask == null) return;
        if (!mounted ||
            !identical(_controller, controller) ||
            _backgroundEffectId == 'off') {
          nextBackgroundMask.dispose();
          return;
        }
        final previousBackgroundMask = _backgroundMaskImage;
        setState(() => _backgroundMaskImage = nextBackgroundMask);
        previousBackgroundMask?.dispose();
      });
    } catch (error) {
      if (mounted) _showSnack('تعذر تشغيل أدوات التتبع والعزل على هذا الجهاز: $error');
    }
  }

  Future<void> _stopFaceDetection(CameraController controller) async {
    if (controller.value.isStreamingImages) {
      try {
        await controller.stopImageStream();
      } catch (_) {
        // Camera may already be stopping during a lifecycle transition.
      }
    }
    final previousSkinMask = _skinMaskImage;
    final previousBackgroundMask = _backgroundMaskImage;
    if (mounted) setState(() {
      _detectedFaces = const [];
      _faceImageSize = null;
      _skinMaskImage = null;
      _backgroundMaskImage = null;
    });
    previousSkinMask?.dispose();
    previousBackgroundMask?.dispose();
    _faceSmoother.reset();
    final faceService = _faceFilterService;
    _faceFilterService = null;
    if (faceService != null) await faceService.close();
    final backgroundService = _backgroundSegmentationService;
    _backgroundSegmentationService = null;
    if (backgroundService != null) await backgroundService.close();
  }

  Widget _buildFaceFilterPicker() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsetsDirectional.only(start: 8, bottom: 3),
          child: Text('فلاتر الوجه التفاعلية', style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w600)),
        ),
        SizedBox(height: 42, child: ListView(
          scrollDirection: Axis.horizontal,
          children: FaceFilterCatalog.values.map((preset) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: ChoiceChip(
              avatar: Text(preset.emoji.isEmpty ? '◯' : preset.emoji, style: const TextStyle(fontSize: 15)),
              label: Text(preset.name),
              selected: _activeFaceFilter.id == preset.id,
              onSelected: _isRecording || _isCapturing ? null : (_) => unawaited(_selectFaceFilter(preset)),
              visualDensity: VisualDensity.compact,
              labelStyle: const TextStyle(color: Colors.white, fontSize: 10),
              backgroundColor: const Color(0xFF20232D),
              selectedColor: const Color(0xFF6846D9),
              side: BorderSide.none,
            ),
          )).toList(),
        )),
        if (_activeFaceFilter.id != 'off')
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              _detectedFaces.isEmpty ? 'وجّه الكاميرا نحو وجه لعرض الفلتر • معالجة محلية على الجهاز' : 'تم اكتشاف ${_detectedFaces.length} وجه • ${_activeFaceFilter.description}',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white54, fontSize: 9),
            ),
          ),
      ],
    );
  }

  Widget _buildSkinTonePicker() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsetsDirectional.only(start: 8, bottom: 3),
          child: Text('لون البشرة', style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w600)),
        ),
        SizedBox(height: 42, child: ListView(
          scrollDirection: Axis.horizontal,
          children: SkinToneCatalog.values.map((tone) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: ChoiceChip(
              avatar: tone.id == 'off'
                  ? const Icon(Icons.block, size: 15)
                  : CircleAvatar(radius: 8, backgroundColor: tone.color),
              label: Text(tone.name),
              selected: _activeSkinTone.id == tone.id,
              onSelected: _isRecording || _isCapturing ? null : (_) => unawaited(_selectSkinTone(tone)),
              visualDensity: VisualDensity.compact,
              labelStyle: const TextStyle(color: Colors.white, fontSize: 10),
              backgroundColor: const Color(0xFF20232D),
              selectedColor: const Color(0xFF6846D9),
              side: BorderSide.none,
            ),
          )).toList(),
        )),
        if (_activeSkinTone.id != 'off') ...[
          Row(children: [
            const Text('شدة اللون', style: TextStyle(color: Colors.white54, fontSize: 10)),
            Expanded(child: Slider(
              value: _skinToneIntensity,
              min: 0,
              max: 1,
              divisions: 20,
              onChanged: _isRecording || _isCapturing ? null : (value) => setState(() => _skinToneIntensity = value),
              onChangeEnd: _saveSkinToneIntensity,
            )),
            Text('${(_skinToneIntensity * 100).round()}%', style: const TextStyle(color: Colors.white70, fontSize: 10)),
          ]),
        ],
        if (_activeSkinTone.id != 'off')
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Text(
              _detectedFaces.isEmpty ? 'اختر درجة اللون ووجّه الكاميرا نحو وجهك' : '${_activeSkinTone.description} • معالجة محلية على الجهاز',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white54, fontSize: 9),
            ),
          ),
      ],
    );
  }

  Future<void> _saveEffectIntensity(double value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('settings.effectIntensity', value.clamp(0.0, 1.0).toDouble());
  }


  Future<void> _pickBackgroundMusic() async {
    if (_isRecording || _isCapturing) return;
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.audio,
        allowMultiple: false,
        withData: false,
      );
      if (result == null || result.files.isEmpty) return;
      final selected = result.files.single;
      final sourcePath = selected.path;
      if (sourcePath == null || sourcePath.isEmpty) {
        _showSnack('تعذر الوصول إلى ملف الموسيقى المحدد.');
        return;
      }
      final source = File(sourcePath);
      if (!await source.exists()) {
        _showSnack('ملف الموسيقى غير موجود.');
        return;
      }
      final support = await getApplicationSupportDirectory();
      final musicDirectory = Directory('${support.path}/CamStory/music');
      await musicDirectory.create(recursive: true);
      final safeName = selected.name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
      final destination = File(
        '${musicDirectory.path}/music_${DateTime.now().microsecondsSinceEpoch}_${safeName.isEmpty ? 'track' : safeName}',
      );
      final previousPath = _backgroundMusicPath;
      await _audioPreviewEngine.stop();
      await source.copy(destination.path);
      if (previousPath != null && previousPath != destination.path) {
        final previousFile = File(previousPath);
        if (await previousFile.exists()) await previousFile.delete();
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('settings.backgroundMusicPath', destination.path);
      await prefs.setString('settings.backgroundMusicName', selected.name);
      await prefs.setBool('settings.backgroundMusicEnabled', true);
      if (!mounted) return;
      setState(() {
        _backgroundMusicPath = destination.path;
        _backgroundMusicName = selected.name;
        _backgroundMusicEnabled = true;
        _musicPreviewing = false;
      });
      _showSnack('تم اختيار الموسيقى. يمكنك معاينتها قبل التسجيل.');
    } catch (error) {
      _showSnack('تعذر اختيار الموسيقى: $error');
    }
  }

  Future<void> _toggleBackgroundMusicPreview() async {
    final path = _backgroundMusicPath;
    if (path == null || path.isEmpty) return;
    if (_musicPreviewing) {
      await _audioPreviewEngine.stop();
      if (mounted) setState(() => _musicPreviewing = false);
      return;
    }
    try {
      await _audioPreviewEngine.initialize();
      if (mounted) setState(() => _musicPreviewing = true);
      unawaited(_audioPreviewEngine.playFile(path).catchError((Object error) {
        if (mounted) {
          setState(() => _musicPreviewing = false);
          _showSnack('تعذرت معاينة الموسيقى: $error');
        }
      }));
    } catch (error) {
      if (mounted) setState(() => _musicPreviewing = false);
      _showSnack('تعذرت معاينة الموسيقى: $error');
    }
  }

  Future<void> _clearBackgroundMusic() async {
    await _audioPreviewEngine.stop();
    final oldPath = _backgroundMusicPath;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('settings.backgroundMusicPath');
    await prefs.remove('settings.backgroundMusicName');
    await prefs.remove('settings.backgroundMusicEnabled');
    if (oldPath != null) {
      final oldFile = File(oldPath);
      if (await oldFile.exists()) await oldFile.delete();
    }
    if (mounted) {
      setState(() {
        _backgroundMusicPath = null;
        _backgroundMusicName = '';
        _backgroundMusicEnabled = true;
        _musicPreviewing = false;
      });
    }
  }


  Future<void> _setBackgroundMusicEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('settings.backgroundMusicEnabled', enabled);
    if (!enabled) await _audioPreviewEngine.stop();
    if (mounted) {
      setState(() {
        _backgroundMusicEnabled = enabled;
        if (!enabled) _musicPreviewing = false;
      });
    }
  }

  Future<void> _setMusicMode(String value) async {
    if (value != 'mix' && value != 'replace') return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('settings.musicMode', value);
    if (mounted) setState(() => _musicMode = value);
  }

  Future<void> _setAudioGain({required bool music, required double value}) async {
    final gain = value.clamp(0.0, 2.0).toDouble();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(music ? 'settings.musicGain' : 'settings.microphoneGain', gain);
    if (!mounted) return;
    setState(() {
      if (music) {
        _musicGain = gain;
      } else {
        _microphoneGain = gain;
      }
    });
  }

  Future<void> _selectAudioEffect(String effectId) async {
    final preset = AudioEffectCatalog.byId(effectId);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('settings.audioEffect', preset.id);
    if (!mounted) return;
    setState(() => _selectedAudioEffectId = preset.id);
    try {
      await _audioPreviewEngine.initialize();
      await _audioPreviewEngine.previewEffect(preset.id);
    } catch (error) {
      _showSnack('تعذر تشغيل معاينة المؤثر الصوتي: $error');
    }
    await _playSelectionFeedback();
  }

  Widget _buildAudioOptions() {
    final selectedEffect = AudioEffectCatalog.byId(_selectedAudioEffectId);
    return Theme(
      data: Theme.of(context).copyWith(
        dividerColor: Colors.white12,
        unselectedWidgetColor: Colors.white70,
      ),
      child: ExpansionTile(
        dense: true,
        tilePadding: const EdgeInsets.symmetric(horizontal: 8),
        childrenPadding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
        leading: const Icon(Icons.graphic_eq_rounded, color: Colors.white70, size: 19),
        title: const Text('الصوت والمؤثرات', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
        subtitle: Text(
          'صوت الفيديو: ${_recordVideoAudioEnabled ? 'تشغيل' : 'إيقاف'} • المؤثرات: ${_soundEffectsEnabled ? 'تشغيل' : 'إيقاف'}',
          style: const TextStyle(color: Colors.white54, fontSize: 10),
        ),
        children: [
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            value: _recordVideoAudioEnabled,
            title: const Text('صوت الفيديو', style: TextStyle(color: Colors.white, fontSize: 12)),
            subtitle: const Text('تشغيل أو كتم صوت الميكروفون في تسجيل الفيديو', style: TextStyle(color: Colors.white54, fontSize: 10)),
            onChanged: _isRecording || _isCapturing ? null : (value) => unawaited(_setVideoAudioEnabled(value)),
          ),
          const Divider(color: Colors.white12, height: 12),
          Row(children: [
            const Icon(Icons.music_note_rounded, color: Colors.white70, size: 18),
            const SizedBox(width: 7),
            const Expanded(
              child: Text('الموسيقى الخلفية', style: TextStyle(color: Colors.white, fontSize: 12)),
            ),
            TextButton.icon(
              onPressed: _isRecording || _isCapturing ? null : _pickBackgroundMusic,
              icon: const Icon(Icons.library_music_outlined, size: 16),
              label: const Text('اختيار'),
            ),
          ]),
          if (_backgroundMusicPath != null) ...[
            SwitchListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              value: _backgroundMusicEnabled,
              title: const Text('إدراج الموسيقى في الفيديو', style: TextStyle(color: Colors.white, fontSize: 11)),
              onChanged: _isRecording || _isCapturing ? null : _setBackgroundMusicEnabled,
            ),
            Text(
              _backgroundMusicName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white70, fontSize: 10),
            ),
            Row(children: [
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: _toggleBackgroundMusicPreview,
                icon: Icon(_musicPreviewing ? Icons.stop_circle_outlined : Icons.play_circle_outline,
                    color: Colors.white),
                tooltip: _musicPreviewing ? 'إيقاف المعاينة' : 'معاينة الموسيقى',
              ),
              const Spacer(),
              TextButton(
                onPressed: _isRecording || _isCapturing ? null : _clearBackgroundMusic,
                child: const Text('إزالة', style: TextStyle(color: Colors.redAccent, fontSize: 11)),
              ),
            ]),
            Row(children: [
              const Text('طريقة الدمج', style: TextStyle(color: Colors.white70, fontSize: 10)),
              const Spacer(),
              DropdownButton<String>(
                value: _musicMode,
                dropdownColor: const Color(0xFF20232D),
                style: const TextStyle(color: Colors.white, fontSize: 11),
                underline: const SizedBox.shrink(),
                items: const [
                  DropdownMenuItem(value: 'mix', child: Text('مزج مع صوت الميكروفون')),
                  DropdownMenuItem(value: 'replace', child: Text('استبدال الصوت الأصلي')),
                ],
                onChanged: _isRecording || _isCapturing
                    ? null
                    : (value) { if (value != null) unawaited(_setMusicMode(value)); },
              ),
            ]),
            if (_musicMode == 'mix') ...[
              Row(children: [
                const SizedBox(width: 74, child: Text('الميكروفون', style: TextStyle(color: Colors.white54, fontSize: 10))),
                Expanded(child: Slider(
                  value: _microphoneGain,
                  min: 0,
                  max: 2,
                  divisions: 40,
                  onChanged: _isRecording || _isCapturing ? null : (value) => setState(() => _microphoneGain = value),
                  onChangeEnd: (value) => unawaited(_setAudioGain(music: false, value: value)),
                )),
                Text('${(_microphoneGain * 100).round()}%', style: const TextStyle(color: Colors.white70, fontSize: 10)),
              ]),
            ],
            Row(children: [
              const SizedBox(width: 74, child: Text('الموسيقى', style: TextStyle(color: Colors.white54, fontSize: 10))),
              Expanded(child: Slider(
                value: _musicGain,
                min: 0,
                max: 2,
                divisions: 40,
                onChanged: _isRecording || _isCapturing ? null : (value) => setState(() => _musicGain = value),
                onChangeEnd: (value) => unawaited(_setAudioGain(music: true, value: value)),
              )),
              Text('${(_musicGain * 100).round()}%', style: const TextStyle(color: Colors.white70, fontSize: 10)),
            ]),
            const Text(
              'تُكرر الموسيقى تلقائياً حتى نهاية الفيديو وتُدمج في ملف MP4 بعد التسجيل.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.amberAccent, fontSize: 10),
            ),
          ],
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            value: _soundEffectsEnabled,
            title: const Text('المؤثرات الصوتية', style: TextStyle(color: Colors.white, fontSize: 12)),
            subtitle: const Text('تفعيل اختيار مؤثر صوتي للتسجيل', style: TextStyle(color: Colors.white54, fontSize: 10)),
            onChanged: _isRecording || _isCapturing ? null : (value) => unawaited(_setSoundEffectsEnabled(value)),
          ),
          if (_soundEffectsEnabled) ...[
            Align(
              alignment: Alignment.centerRight,
              child: Text('اختيار المؤثر الصوتي', style: TextStyle(color: Colors.white70, fontSize: 11)),
            ),
            Wrap(
              spacing: 5,
              runSpacing: 2,
              children: AudioEffectCatalog.values.map((effect) => ChoiceChip(
                label: Text(effect.name),
                selected: selectedEffect.id == effect.id,
                onSelected: _isRecording || _isCapturing ? null : (_) => unawaited(_selectAudioEffect(effect.id)),
                visualDensity: VisualDensity.compact,
                labelStyle: const TextStyle(color: Colors.white, fontSize: 10),
                backgroundColor: const Color(0xFF20232D),
                selectedColor: const Color(0xFF6846D9),
                side: BorderSide.none,
              )).toList(),
            ),
            const Padding(
              padding: EdgeInsets.only(top: 5),
              child: Text(
                'اضغط على أي مؤثر لسماع عينة صوتية معالجة قبل التسجيل. تُطبّق المعالجة أيضاً على صوت الفيديو بعد التسجيل في Android.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.amberAccent, fontSize: 10),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _applyZoom(double requestedZoom) async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    // Enforce the product limits for every input path (slider and pinch),
    // not only the visible slider's range.
    final maxAllowed = ZoomPresets.capForLens(
      _maxZoom,
      frontCamera: _isFrontCamera,
    );
    final minAllowed = math.min(_minZoom, maxAllowed).toDouble();
    final zoom = ZoomPresets.clamp(requestedZoom, minAllowed, maxAllowed);
    try {
      await controller.setZoomLevel(zoom);
      if (mounted) setState(() => _currentZoom = zoom);
    } catch (error) {
      _showSnack('تعذر تغيير التقريب: $error');
    }
  }

  Widget _buildZoomControls() {
    // Front selfie camera is capped at 5x; rear camera can reach 10x,
    // subject to the physical zoom range reported by the device.
    final requestedLimit = _isFrontCamera ? 5.0 : 10.0;
    final sliderMin = math.max(1.0, _minZoom).toDouble();
    final sliderMax = math.min(requestedLimit, _maxZoom).toDouble();
    final safeMax = math.max(sliderMin, sliderMax);
    final canZoom = safeMax > sliderMin;
    final value = _currentZoom.clamp(sliderMin, safeMax).toDouble();
    final divisions = canZoom
        ? ((safeMax - sliderMin) / 0.5).round().clamp(1, 18)
        : null;
    final marks = List<double>.generate(
      math.max(1, ((safeMax - sliderMin) / 0.5).floor() + 1),
      (index) => sliderMin + index * 0.5,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Text('التقريب', style: TextStyle(color: Colors.white70, fontSize: 11)),
              const Spacer(),
              Text('${value.toStringAsFixed(1)}x',
                style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              showValueIndicator: ShowValueIndicator.always,
              activeTrackColor: const Color(0xFF9A72FF),
              inactiveTrackColor: Colors.white24,
              thumbColor: const Color(0xFFB58CFF),
              overlayColor: const Color(0x339A72FF),
            ),
            child: Slider(
              value: value,
              min: sliderMin,
              max: canZoom ? safeMax : sliderMin + 0.001,
              divisions: divisions,
              label: '${value.toStringAsFixed(1)}x',
              onChanged: canZoom ? (next) => setState(() => _currentZoom = next) : null,
              onChangeEnd: canZoom ? _applyZoom : null,
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final mark in marks)
                if (mark >= sliderMin && mark <= safeMax)
                  Text(mark.toStringAsFixed(1), style: const TextStyle(color: Colors.white54, fontSize: 8))
                else
                  const SizedBox.shrink(),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _captureWithConfiguredTimer() async {
    if (_captureTimerSeconds > 0) {
      await _startCountdownAndCapture();
    } else if (_captureMode == 'video') {
      await _startRecording();
    } else {
      await _capturePhoto();
    }
  }

  Future<void> _startCountdownAndCapture() async {
    if (_controller == null || _isRecording || _isCapturing ||
        _countdownValue > 0) {
      return;
    }

    for (var value = _captureTimerSeconds; value > 0; value--) {
      if (!mounted) return;
      setState(() => _countdownValue = value);
      await Future<void>.delayed(const Duration(seconds: 1));
    }
    if (!mounted) return;
    setState(() => _countdownValue = 0);
    if (_captureMode == 'video') {
      await _startRecording();
    } else {
      await _capturePhoto();
    }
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
    final wasFaceStreamActive = controller.value.isStreamingImages;
    if (wasFaceStreamActive) await _stopFaceDetection(controller);
    try {
      final file = await controller.takePicture();
      await MediaService.importCapture(
        file.path,
        isVideo: false,
        effect: _activeEffect,
        template: _activeTemplate,
        preserveOriginal: _saveOriginal,
        imageQuality: _photoQuality,
        effectIntensity: _effectIntensity,
      );
      if (_hapticsEnabled) await HapticFeedback.mediumImpact();
      _showSnack('Photo saved to CamStory Library');
    } catch (error) {
      _showSnack('Photo capture failed: $error');
    } finally {
      if (wasFaceStreamActive && mounted && _hasActiveLiveEffects) {
        await _startFaceDetection(controller, controller.description);
      }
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

    final wasFaceStreamActive = controller.value.isStreamingImages;
    if (wasFaceStreamActive) await _stopFaceDetection(controller);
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
      if (wasFaceStreamActive && mounted && _hasActiveLiveEffects) {
        await _startFaceDetection(controller, controller.description);
      }
    }
  }

  Future<void> _stopRecording({bool silent = false}) async {
    final controller = _controller;
    if (controller == null || !_isRecording) return;

    _recordingTimer?.cancel();
    _recordingTimer = null;
    try {
      final file = await controller.stopVideoRecording();
      await MediaService.importCapture(
        file.path,
        isVideo: true,
        audioEffectId: _soundEffectsEnabled ? _selectedAudioEffectId : 'original',
        backgroundMusicPath: _backgroundMusicEnabled ? _backgroundMusicPath : null,
        musicMode: _musicMode,
        microphoneGain: _microphoneGain,
        musicGain: _musicGain,
      );
      if (!mounted) return;
      setState(() {
        _isRecording = false;
        _recordingDuration = Duration.zero;
        _recordingStartTime = null;
      });
      if (!silent) _showSnack('Video captured: ${file.name}');
      if (_hasActiveLiveEffects) {
        await _startFaceDetection(controller, controller.description);
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _isRecording = false;
          _recordingStartTime = null;
        });
      }
      if (!silent) _showSnack('Recording could not stop: $error');
      if (_hasActiveLiveEffects) {
        await _startFaceDetection(controller, controller.description);
      }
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
      return const Center(child: CircularProgressIndicator());
    }
    if (_errorMessage != null) {
      return Center(child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.error_outline, size: 52, color: Colors.red),
          const SizedBox(height: 12),
          Text(_errorMessage!, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          FilledButton(onPressed: () => unawaited(_initializeCamera()), child: const Text('Retry')),
          TextButton(onPressed: openAppSettings, child: const Text('Open app settings')),
        ]),
      ));
    }
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return const Center(child: Text('Camera not ready'));
    }

    return Column(children: [
      SizedBox(height: 52, child: Row(children: [
        const SizedBox(width: 14),
        const Icon(Icons.camera_alt_rounded, color: Colors.white),
        const SizedBox(width: 8),
        const Text('CamStory', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
        const Spacer(),
        IconButton(
          tooltip: 'المعرض',
          onPressed: _isRecording ? null : () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const GalleryScreen())),
          icon: const Icon(Icons.photo_library_outlined, color: Colors.white),
        ),
        IconButton(
          tooltip: 'الإعدادات',
          onPressed: _isRecording ? null : () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SettingsScreen())).then((_) => _refreshPreferences()),
          icon: const Icon(Icons.tune_rounded, color: Colors.white),
        ),
        IconButton(
          tooltip: 'تبديل الكاميرا',
          onPressed: _isRecording ? null : () => unawaited(_switchCamera()),
          icon: const Icon(Icons.cameraswitch, color: Colors.white),
        ),
        const SizedBox(width: 4),
      ])),
      Expanded(flex: 2, child: Center(child: LayoutBuilder(builder: (context, constraints) {
        final previewSize = controller.value.previewSize;
        final deviceOrientation = controller.value.deviceOrientation;
        final isPortrait = deviceOrientation == DeviceOrientation.portraitUp ||
            deviceOrientation == DeviceOrientation.portraitDown;
        final previewWidth = previewSize == null
            ? constraints.maxWidth
            : (isPortrait ? previewSize.height : previewSize.width);
        final previewHeight = previewSize == null
            ? constraints.maxHeight
            : (isPortrait ? previewSize.width : previewSize.height);
        final flashActive = _isFrontCamera && _selfieFlashEnabled;
        final flashDecoration = _selfieFlashColorId == 'rainbow'
            ? const BoxDecoration(
                gradient: LinearGradient(colors: [Color(0xFFFF5D8F), Color(0xFFFFD166), Color(0xFF62E6C8), Color(0xFF68A9FF), Color(0xFFB68CFF)]),
                borderRadius: BorderRadius.all(Radius.circular(22)),
                boxShadow: [BoxShadow(color: Color(0x88B68CFF), blurRadius: 24, spreadRadius: 2)],
              )
            : BoxDecoration(
                color: _selfieFlashColor.withValues(alpha: _selfieFlashIntensity),
                borderRadius: BorderRadius.circular(22),
                boxShadow: [BoxShadow(color: _selfieFlashColor.withValues(alpha: 0.35 + _selfieFlashIntensity * 0.55), blurRadius: 18 + _selfieFlashIntensity * 28, spreadRadius: 1 + _selfieFlashIntensity * 4)],
              );
        // Reserve only a narrow 5 dp ring for the screen flash. The flash is
        // decorative lighting around the preview, not a second camera frame.
        final frameThickness = flashActive ? _selfieFlashFrameThickness : 0.0;
        final availableInnerWidth = math.max(
          1.0,
          constraints.maxWidth - frameThickness * 2,
        ).toDouble();
        final availableInnerHeight = math.max(
          1.0,
          constraints.maxHeight - frameThickness * 2,
        ).toDouble();
        final targetRatio = _aspectRatio.clamp(0.25, 3.0).toDouble();
        final innerSize = availableInnerWidth / availableInnerHeight > targetRatio
            ? Size(availableInnerHeight * targetRatio, availableInnerHeight)
            : Size(availableInnerWidth, availableInnerWidth / targetRatio);
        return SizedBox(
          width: innerSize.width + frameThickness * 2,
          height: innerSize.height + frameThickness * 2,
          child: Container(
            padding: EdgeInsets.all(frameThickness),
            decoration: flashActive ? flashDecoration : null,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(flashActive ? 28 : 18),
              child: Stack(fit: StackFit.expand, children: [
              ColoredBox(
                color: const Color(0xFF090A0E),
                child: FittedBox(
                  fit: BoxFit.cover,
                  child: SizedBox(
                    width: previewWidth,
                    height: previewHeight,
                    child: TemplateOverlay(
                      template: _activeTemplate,
                      child: EffectFilter(
                        preset: _activeEffect,
                        intensity: _effectIntensity,
                        child: CameraPreview(controller),
                      ),
                    ),
                  ),
                ),
              ),
              if (_backgroundEffectId != 'off' && _backgroundMaskImage != null)
                BackgroundBlurOverlay(
                  mask: _backgroundMaskImage!,
                  sigma: _backgroundEffectId == 'strong' ? 18 : 8,
                  mirror: _isFrontCamera,
                ),
              if (_hasActiveFaceEffects && _faceImageSize != null)
                Positioned.fill(child: FaceFilterOverlay(
                  faces: _detectedFaces,
                  sourceSize: _faceImageSize!,
                  preset: _activeFaceFilter,
                  skinTone: _activeSkinTone,
                  skinIntensity: _skinToneIntensity,
                  mirror: _isFrontCamera,
                  skinMask: _skinMaskImage,
                )),
              if (_showGrid) const Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _CameraGridPainter()))),
              const Positioned(top: 8, left: 8, child: FpsCounter()),
              if (_countdownValue > 0) CountdownOverlay(value: _countdownValue),
              if (_isRecording) Positioned(top: 8, right: 8, child: RecordingIndicator(duration: _recordingDuration)),
              if (_sceneMode == 'panorama')
                const Center(child: DecoratedBox(
                  decoration: BoxDecoration(color: Colors.black87, borderRadius: BorderRadius.all(Radius.circular(12))),
                  child: Padding(padding: EdgeInsets.all(12), child: Text('وضع البانوراما قيد التطوير')),
                )),
            ]),
            ),
          ),
        );
      }))),
      Expanded(flex: 1, child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          _choiceRow('المشهد', const [
            ('day', 'نهاري'), ('night', 'ليلي'), ('portrait', 'بورتريه'), ('panorama', 'بانوراما'),
          ], _sceneMode, (value) {
            if (value == 'panorama') {
              setState(() => _sceneMode = value);
              _showSnack('البانوراما غير مدعومة بعد في محرك الالتقاط الحالي.');
              return;
            }
            setState(() {
              _sceneMode = value;
              _activeEffect = switch (value) {
                'night' => EffectCatalog.cool,
                'portrait' => EffectCatalog.golden,
                _ => EffectCatalog.neutral,
              };
            });
          }),
          _choiceRow('الالتقاط', const [('photo', 'صورة'), ('video', 'فيديو')], _captureMode,
            (value) => setState(() => _captureMode = value)),
          _choiceRow('الأبعاد', const [
            ('9:16', '9:16'), ('16:9', '16:9'), ('4:3', '4:3'), ('1:1', '1:1'), ('3:2', '3:2'),
          ], _ratioLabel, (value) {
            // Ratios describe the actual preview frame, not the phone
            // orientation. Previously 16:9 was converted to 9:16 in portrait,
            // making both choices render identically.
            setState(() {
              _hasManualAspectRatio = true;
              _aspectRatio = switch (value) {
                '9:16' => 9 / 16,
                '16:9' => 16 / 9,
                '4:3' => 4 / 3,
                '1:1' => 1.0,
                '3:2' => 3 / 2,
                _ => 9 / 16,
              };
            });
          }),
          _buildZoomControls(),
          _buildSelfieFlashControls(),
          _buildBackgroundEffectPicker(),
          _buildFaceFilterPicker(),
          _buildSkinTonePicker(),
          if (_hasActiveFaceEffects)
            const Padding(padding: EdgeInsets.only(bottom: 3), child: Text('تأثيرات الوجه والبشرة تظهر في المعاينة المباشرة؛ دمجها في ملفات الصور والفيديو قيد التطوير.', textAlign: TextAlign.center, style: TextStyle(color: Colors.amberAccent, fontSize: 9))),
          _buildAudioOptions(),
          const Padding(
            padding: EdgeInsets.only(top: 2, bottom: 4),
            child: Text('النسبة تضبط إطار المعاينة حالياً؛ قص الفيديو النهائي بهذه الأبعاد يحتاج محرك تصدير فيديو.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white54, fontSize: 10)),
          ),
          if (!_isRecording) SizedBox(height: 34, child: ListView(
            scrollDirection: Axis.horizontal,
            children: EffectCatalog.values.map((p) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: ChoiceChip(label: Text(p.name), selected: _activeEffect.id == p.id,
                onSelected: (_) => unawaited(_selectVisualEffect(p)), visualDensity: VisualDensity.compact),
            )).toList(),
          )),
          if (!_isRecording)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(children: [
                const SizedBox(width: 54, child: Text('شدة الفلتر', style: TextStyle(color: Colors.white70, fontSize: 10))),
                Expanded(child: Slider(
                  value: _effectIntensity,
                  min: 0,
                  max: 1,
                  divisions: 20,
                  label: '${(_effectIntensity * 100).round()}%',
                  onChanged: (value) => setState(() => _effectIntensity = value),
                  onChangeEnd: (value) => unawaited(_saveEffectIntensity(value)),
                  activeColor: const Color(0xFF9B7BFF),
                  inactiveColor: Colors.white24,
                )),
                SizedBox(width: 34, child: Text('${(_effectIntensity * 100).round()}%', style: const TextStyle(color: Colors.white, fontSize: 10))),
              ]),
            ),
          if (!_isRecording) SizedBox(height: 34, child: ListView(
            scrollDirection: Axis.horizontal,
            children: TemplateCatalog.values.map((template) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: ChoiceChip(
                avatar: Icon(Icons.auto_awesome, size: 13, color: template.accent),
                label: Text(template.name),
                selected: _activeTemplate.id == template.id,
                onSelected: (_) => unawaited(_selectCaptureTemplate(template)),
                visualDensity: VisualDensity.compact,
              ),
            )).toList(),
          )),
          if (!_isRecording) ResolutionSelector(current: _resolution, onChanged: (v) => unawaited(_changeResolution(v))),
          const SizedBox(height: 4),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            _RoundButton(icon: Icons.timer, label: _captureTimerSeconds == 0 ? 'مؤقت' : '${_captureTimerSeconds}s',
              onTap: _isRecording || _isCapturing ? null : () => unawaited(_startCountdownAndCapture())),
            _CaptureButton(isRecording: _isRecording, onTap: _captureMode == 'video'
              ? (_isRecording ? () => unawaited(_stopRecording()) : () => unawaited(_captureWithConfiguredTimer()))
              : () => unawaited(_captureWithConfiguredTimer())),
            _RoundButton(icon: _captureMode == 'video' ? Icons.photo_camera : Icons.videocam_outlined,
              label: _captureMode == 'video' ? 'صورة' : 'فيديو',
              onTap: _isRecording || _isCapturing ? null : () => setState(() {
                _captureMode = _captureMode == 'video' ? 'photo' : 'video';
              })),
          ]),
        ]),
      )),
    ]);
  }

  String get _ratioLabel {
    bool near(double value) => (_aspectRatio - value).abs() < 0.015;
    if (near(9 / 16)) return '9:16';
    if (near(16 / 9)) return '16:9';
    if (near(3 / 4) || near(4 / 3)) return '4:3';
    if (near(1.0)) return '1:1';
    if (near(2 / 3) || near(3 / 2)) return '3:2';
    return '9:16';
  }

  Widget _choiceRow(String label, List<(String, String)> values, String selected, ValueChanged<String> onSelected) {
    return Row(children: [
      SizedBox(width: 54, child: Text(label, style: const TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.w600))),
      Expanded(child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(
        children: values.map((entry) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: ChoiceChip(
            label: Text(entry.$2), selected: selected == entry.$1,
            onSelected: (_) => onSelected(entry.$1),
            visualDensity: VisualDensity.compact, padding: EdgeInsets.zero,
            labelStyle: TextStyle(fontSize: 10, color: selected == entry.$1 ? Colors.white : Colors.white70),
            backgroundColor: const Color(0xFF20232D), selectedColor: const Color(0xFF6846D9), side: BorderSide.none,
          ),
        )).toList(),
      ))),
    ]);
  }
}

class _CameraGridPainter extends CustomPainter {
  const _CameraGridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withOpacity(0.28)
      ..strokeWidth = 0.7;
    for (var i = 1; i < 3; i++) {
      final x = size.width * i / 3;
      final y = size.height * i / 3;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _CameraGridPainter oldDelegate) => false;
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
