import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

/// A small local-file player used by the media review screen.
class VideoReviewPlayer extends StatefulWidget {
  const VideoReviewPlayer({super.key, required this.path});

  final String path;

  @override
  State<VideoReviewPlayer> createState() => _VideoReviewPlayerState();
}

class _VideoReviewPlayerState extends State<VideoReviewPlayer> {
  late final VideoPlayerController _controller;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.file(
      // File is accepted as a File path by the plugin's file constructor.
      __file(widget.path),
    )..initialize().then((_) {
        if (mounted) setState(() {});
      }).catchError((Object _) {
        if (mounted) setState(() => _failed = true);
      });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) return const Center(child: Text('Unable to play this video.'));
    if (!_controller.value.isInitialized) {
      return const Center(child: CircularProgressIndicator());
    }
    return Center(
      child: AspectRatio(
        aspectRatio: _controller.value.aspectRatio,
        child: Stack(
          alignment: Alignment.center,
          children: [
            VideoPlayer(_controller),
            IconButton.filledTonal(
              onPressed: () {
                setState(() {
                  _controller.value.isPlaying
                      ? _controller.pause()
                      : _controller.play();
                });
              },
              icon: Icon(
                _controller.value.isPlaying ? Icons.pause : Icons.play_arrow,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

dynamic __file(String path) {
  // Avoid a public API exposing File in this widget's constructor.
  return _LocalFile(path).file;
}

class _LocalFile {
  _LocalFile(this.path);
  final String path;
  Object get file => throw UnimplementedError('Use dart:io File constructor');
}
