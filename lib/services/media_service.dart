import 'dart:convert';
import 'dart:typed_data';
import 'dart:io';

import 'package:flutter/foundation.dart' show compute;
import 'package:path_provider/path_provider.dart';

import 'audio_video_effect_service.dart';

import '../core/effects/effect_preset.dart';
import '../core/effects/still_image_renderer.dart';
import '../core/templates/capture_template.dart';

class MediaItem {
  const MediaItem({
    required this.path,
    required this.isVideo,
    required this.createdAt,
  });

  final String path;
  final bool isVideo;
  final DateTime createdAt;

  Map<String, Object> toJson() => {
        'path': path,
        'isVideo': isVideo,
        'createdAt': createdAt.toIso8601String(),
      };

  factory MediaItem.fromJson(Map<String, dynamic> json) => MediaItem(
        path: json['path'] as String,
        isVideo: json['isVideo'] as bool? ?? false,
        createdAt: DateTime.parse(json['createdAt'] as String),
      );
}

abstract final class MediaService {
  static Future<Directory> get _directory async {
    final documents = await getApplicationDocumentsDirectory();
    final directory = Directory('${documents.path}/CamStory/media');
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }
    return directory;
  }

  static Future<File> _indexFile() async {
    final directory = await _directory;
    return File('${directory.path}/media-index.json');
  }

  static Future<MediaItem> importCapture(
    String sourcePath, {
    required bool isVideo,
    EffectPreset effect = EffectCatalog.neutral,
    CaptureTemplate template = TemplateCatalog.clean,
    bool preserveOriginal = false,
    int imageQuality = 92,
    double effectIntensity = 1.0,
    String audioEffectId = 'original',
    String? backgroundMusicPath,
    String musicMode = 'mix',
    double microphoneGain = 1.0,
    double musicGain = 0.35,
  }) async {
    final source = File(sourcePath);
    if (!await source.exists()) {
      throw FileSystemException('Captured media file does not exist', sourcePath);
    }

    final directory = await _directory;
    final extension = isVideo ? 'mp4' : 'jpg';
    final prefix = isVideo ? 'VID' : 'IMG';
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final destination = File('${directory.path}/${prefix}_$stamp.$extension');
    MediaItem? originalItem;
    if (isVideo) {
      final processedPath = await AudioVideoEffectService.process(
        sourcePath,
        effectId: audioEffectId,
        musicPath: backgroundMusicPath,
        musicMode: musicMode,
        microphoneGain: microphoneGain,
        musicGain: musicGain,
      );
      try {
        await File(processedPath).copy(destination.path);
      } finally {
        if (processedPath != sourcePath) {
          final processedFile = File(processedPath);
          if (await processedFile.exists()) await processedFile.delete();
        }
      }
    } else {
      if (preserveOriginal) {
        final original = File('${directory.path}/ORG_$stamp.jpg');
        await source.copy(original.path);
        originalItem = MediaItem(path: original.path, isVideo: false, createdAt: DateTime.now());
      }
      final rendered = await compute(_renderStillImage, <String, Object>{
        'bytes': await source.readAsBytes(),
        'effectId': effect.id,
        'templateId': template.id,
        'quality': imageQuality,
        'intensity': effectIntensity.clamp(0.0, 1.0),
      });
      await destination.writeAsBytes(rendered, flush: true);
    }

    final item = MediaItem(
      path: destination.path,
      isVideo: isVideo,
      createdAt: DateTime.now(),
    );
    final items = await getAll();
    await _writeIndex([item, if (originalItem != null) originalItem, ...items]);
    return item;
  }

  static Future<List<MediaItem>> getAll() async {
    final index = await _indexFile();
    if (!await index.exists()) return <MediaItem>[];
    try {
      final decoded = jsonDecode(await index.readAsString()) as List<dynamic>;
      final items = <MediaItem>[];
      for (final value in decoded) {
        final item = MediaItem.fromJson(
          Map<String, dynamic>.from(value as Map),
        );
        if (await File(item.path).exists()) items.add(item);
      }
      return items;
    } on FormatException {
      return <MediaItem>[];
    } on TypeError {
      return <MediaItem>[];
    }
  }

  static Future<void> delete(MediaItem item) async {
    final file = File(item.path);
    if (await file.exists()) await file.delete();
    final items = await getAll();
    await _writeIndex(items.where((entry) => entry.path != item.path).toList());
  }

  static Future<void> _writeIndex(List<MediaItem> items) async {
    final index = await _indexFile();
    final temporary = File('${index.path}.tmp');
    await temporary.writeAsString(
      jsonEncode(items.map((item) => item.toJson()).toList()),
      flush: true,
    );
    if (await index.exists()) await index.delete();
    await temporary.rename(index.path);
  }
}


Uint8List _renderStillImage(Map<String, Object> input) {
  final templateId = input['templateId']! as String;
  final template = TemplateCatalog.values.firstWhere(
    (value) => value.id == templateId,
    orElse: () => TemplateCatalog.clean,
  );
  return StillImageRenderer.renderJpeg(
    sourceBytes: input['bytes']! as Uint8List,
    effect: EffectCatalog.byId(input['effectId']! as String),
    template: template,
    quality: input['quality']! as int,
    intensity: (input['intensity'] as num?)?.toDouble() ?? 1.0,
  );
}
