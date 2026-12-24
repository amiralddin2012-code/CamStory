import 'dart:io';

import 'package:flutter/material.dart';

import '../../services/media_service.dart';
import 'video_review_player.dart';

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
      body: item.isVideo
          ? VideoReviewPlayer(path: item.path)
          : Center(
              child: InteractiveViewer(
                child: Image.file(File(item.path), fit: BoxFit.contain),
              ),
            ),
    );
  }
}
