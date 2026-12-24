import 'package:flutter/material.dart';

/// Original CamStory face effects. These are independent of the color-look
/// catalog and are rendered against detected face bounds in the live preview.
class FaceFilterPreset {
  const FaceFilterPreset({
    required this.id,
    required this.name,
    required this.emoji,
    required this.description,
    required this.accent,
    this.secondaryEmoji,
  });

  final String id;
  final String name;
  final String emoji;
  final String? secondaryEmoji;
  final String description;
  final Color accent;
}

abstract final class FaceFilterCatalog {
  static const off = FaceFilterPreset(
    id: 'off', name: 'بدون', emoji: '', description: 'بدون مؤثر وجه',
    accent: Color(0xFF9B7BFF),
  );
  static const puppy = FaceFilterPreset(
    id: 'puppy', name: 'جرو', emoji: '🐶', secondaryEmoji: '🐽',
    description: 'أذنا جرو وأنف لطيف', accent: Color(0xFFFFB45C),
  );
  static const cat = FaceFilterPreset(
    id: 'cat', name: 'قطة', emoji: '🐱', secondaryEmoji: '✨',
    description: 'قناع قطة مع لمعات', accent: Color(0xFFFF8FC7),
  );
  static const crown = FaceFilterPreset(
    id: 'crown', name: 'تاج', emoji: '👑', secondaryEmoji: '✨',
    description: 'تاج ملكي ولمعان', accent: Color(0xFFFFD76A),
  );
  static const hearts = FaceFilterPreset(
    id: 'hearts', name: 'قلوب', emoji: '💖', secondaryEmoji: '💕',
    description: 'قلوب حول الوجه', accent: Color(0xFFFF79B8),
  );
  static const butterfly = FaceFilterPreset(
    id: 'butterfly', name: 'فراشات', emoji: '🦋', secondaryEmoji: '✨',
    description: 'فراشات فوق الوجه', accent: Color(0xFF9D8BFF),
  );
  static const alien = FaceFilterPreset(
    id: 'alien', name: 'فضائي', emoji: '👽', secondaryEmoji: '💫',
    description: 'قناع فضائي', accent: Color(0xFF7DE6A4),
  );
  static const cool = FaceFilterPreset(
    id: 'cool', name: 'نظارات', emoji: '😎',
    description: 'نظارات عصرية', accent: Color(0xFF78D8FF),
  );
  static const sparkle = FaceFilterPreset(
    id: 'sparkle', name: 'توهج', emoji: '🌟', secondaryEmoji: '✨',
    description: 'نجوم متلألئة حول الوجه', accent: Color(0xFFFFE28A),
  );

  static const values = <FaceFilterPreset>[
    off, puppy, cat, crown, hearts, butterfly, alien, cool, sparkle,
  ];

  static FaceFilterPreset byId(String id) =>
      values.firstWhere((preset) => preset.id == id, orElse: () => off);
}
