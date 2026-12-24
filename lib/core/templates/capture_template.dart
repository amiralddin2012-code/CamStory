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

  static const social = CaptureTemplate(
    id: 'social',
    name: 'Social',
    headline: 'SHARE THE MOMENT',
    caption: 'MADE WITH CAMSTORY',
    accent: Color(0xFFFFB4D2),
  );

  static const travel = CaptureTemplate(
    id: 'travel',
    name: 'Travel',
    headline: 'ON THE ROAD',
    caption: 'COLLECT THE JOURNEY',
    accent: Color(0xFF9FE7D5),
  );

  static const minimal = CaptureTemplate(
    id: 'minimal',
    name: 'Minimal',
    headline: 'MOMENTS',
    caption: 'STAY PRESENT',
    accent: Color(0xFFE5E7EB),
  );

  static const birthday = CaptureTemplate(
    id: 'birthday',
    name: 'Birthday',
    headline: 'HAPPY DAY',
    caption: 'MAKE A WISH',
    accent: Color(0xFFFFC1E3),
  );

  static const foodie = CaptureTemplate(
    id: 'foodie',
    name: 'Foodie',
    headline: 'GOOD TASTE',
    caption: 'SERVED WITH LOVE',
    accent: Color(0xFFFFB36B),
  );

  static const event = CaptureTemplate(
    id: 'event',
    name: 'Event',
    headline: 'THE MOMENT',
    caption: 'A DAY TO REMEMBER',
    accent: Color(0xFF9AD7FF),
  );

  static const values = <CaptureTemplate>[
    clean, memory, story, night, social, travel, minimal,
    birthday, foodie, event,
  ];

  static CaptureTemplate byId(String id) => values.firstWhere(
        (template) => template.id == id,
        orElse: () => clean,
      );
}
