import 'package:flutter/material.dart';

class CaptureTemplate {
  const CaptureTemplate({
    required this.id,
    required this.name,
    required this.headline,
    required this.caption,
    required this.accent,
    this.showFrame = true,
  });

  final String id;
  final String name;
  final String headline;
  final String caption;
  final Color accent;
  final bool showFrame;
}

abstract final class TemplateCatalog {
  static const clean = CaptureTemplate(
    id: 'clean',
    name: 'Clean',
    headline: '',
    caption: '',
    accent: Colors.white,
    showFrame: false,
  );

  static const memory = CaptureTemplate(
    id: 'memory',
    name: 'Memory',
    headline: 'A LITTLE MOMENT',
    caption: 'KEEP THIS ONE',
    accent: Color(0xFFFFD7A1),
  );

  static const story = CaptureTemplate(
    id: 'story',
    name: 'Story',
    headline: 'TODAY',
    caption: 'LIFE IN FRAMES',
    accent: Color(0xFFB8A2FF),
  );

  static const night = CaptureTemplate(
    id: 'night',
    name: 'Neon',
    headline: 'AFTER DARK',
    caption: 'CITY LIGHTS',
    accent: Color(0xFF67E8F9),
  );

  static const values = <CaptureTemplate>[clean, memory, story, night];
}
