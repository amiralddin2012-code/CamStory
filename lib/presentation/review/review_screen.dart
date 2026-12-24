import 'dart:io';

import 'package:flutter/material.dart';

import '../../services/media_service.dart';

class ReviewScreen extends StatelessWidget {
  const ReviewScreen({super.key, required this.item});

  final MediaItem item;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text(item.isVideo ? 'Video review' : 'Photo review'),
        backgroundColor: Colors.black,
      ),
      body: Center(
        child: item.isVideo
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.video_file_outlined,
                    color: Colors.white70,
                    size: 88,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Video saved',
                    style: TextStyle(color: Colors.white),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    item.path.split(Platform.pathSeparator).last,
                    style: const TextStyle(color: Colors.white54),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Video playback will be added with the media-player stage.',
                    style: TextStyle(color: Colors.white54),
                  ),
                ],
              )
            : InteractiveViewer(
                child: Image.file(File(item.path), fit: BoxFit.contain),
              ),
      ),
    );
  }
}
