import 'dart:io';

import 'package:flutter/material.dart';

import '../../services/media_service.dart';
import '../review/review_screen.dart';

class GalleryScreen extends StatefulWidget {
  const GalleryScreen({super.key});

  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> {
  late Future<List<MediaItem>> _items;

  @override
  void initState() {
    super.initState();
    _items = MediaService.getAll();
  }

  Future<void> _refresh() async {
    setState(() => _items = MediaService.getAll());
    await _items;
  }

  Future<void> _delete(MediaItem item) async {
    await MediaService.delete(item);
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('CamStory Library')),
      body: FutureBuilder<List<MediaItem>>(
        future: _items,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Unable to load media: ${snapshot.error}'));
          }
          final items = snapshot.data ?? <MediaItem>[];
          if (items.isEmpty) {
            return const Center(
              child: Text('No captures yet. Take a photo or record a video.'),
            );
          }
          return RefreshIndicator(
            onRefresh: _refresh,
            child: GridView.builder(
              padding: const EdgeInsets.all(8),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 6,
                mainAxisSpacing: 6,
              ),
              itemCount: items.length,
              itemBuilder: (context, index) {
                final item = items[index];
                return GestureDetector(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ReviewScreen(item: item),
                    ),
                  ),
                  onLongPress: () => _delete(item),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: item.isVideo
                        ? const ColoredBox(
                            color: Color(0xFF252938),
                            child: Center(
                              child: Icon(Icons.play_circle_fill,
                                  color: Colors.white, size: 42),
                            ),
                          )
                        : Image.file(
                            File(item.path),
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const ColoredBox(
                              color: Color(0xFF252938),
                              child: Icon(Icons.broken_image),
                            ),
                          ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
