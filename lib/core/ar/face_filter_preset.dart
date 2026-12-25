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
  static const sunglasses = FaceFilterPreset(
    id: 'sunglasses', name: 'نظارات شمسية', emoji: '🕶️',
    description: 'نظارات شمسية تتبع موضع العينين', accent: Color(0xFF78D8FF),
  );
  static const beautyGlow = FaceFilterPreset(
    id: 'beauty_glow', name: 'إشراقة الجمال', emoji: '✨',
    description: 'توهج ناعم يتبع قناع البشرة الحقيقي', accent: Color(0xFFFFD6A5),
  );

  static const eyesBlue = FaceFilterPreset(
    id: 'eyes_blue', name: 'عيون زرقاء', emoji: '🔵',
    description: 'تلوين القزحية بتدرج أزرق مع تتبع العين',
    accent: Color(0xFF42B8FF),
  );
  static const eyesGreen = FaceFilterPreset(
    id: 'eyes_green', name: 'عيون خضراء', emoji: '🟢',
    description: 'تلوين القزحية بالأخضر',
    accent: Color(0xFF55D98A),
  );
  static const eyesHazel = FaceFilterPreset(
    id: 'eyes_hazel', name: 'عيون عسلية', emoji: '🟤',
    description: 'تلوين القزحية بالعسلي',
    accent: Color(0xFFC78B48),
  );
  static const eyesViolet = FaceFilterPreset(
    id: 'eyes_violet', name: 'عيون بنفسجية', emoji: '🟣',
    description: 'تلوين القزحية بالبنفسجي',
    accent: Color(0xFFB18AFF),
  );
  static const eyesBig = FaceFilterPreset(
    id: 'eyes_big', name: 'تكبير العين', emoji: '👁️',
    description: 'تأثير بصري لتوسيع محيط العين',
    accent: Color(0xFF8DDFFF),
  );
  static const eyesSmall = FaceFilterPreset(
    id: 'eyes_small', name: 'تصغير العين', emoji: '👁️',
    description: 'تأثير بصري لتقليل محيط العين',
    accent: Color(0xFF8DDFFF),
  );
  static const noseSlim = FaceFilterPreset(
    id: 'nose_slim', name: 'أنف أنحف', emoji: '👃',
    description: 'تحديد جسر الأنف وإضاءته',
    accent: Color(0xFFFFC59B),
  );
  static const noseButton = FaceFilterPreset(
    id: 'nose_button', name: 'أنف صغير', emoji: '👃',
    description: 'إبراز طرف الأنف بتأثير ناعم',
    accent: Color(0xFFFFB49A),
  );
  static const lipsGloss = FaceFilterPreset(
    id: 'lips_gloss', name: 'شفاه لامعة', emoji: '💋',
    description: 'تلوين الشفتين ولمعة خفيفة',
    accent: Color(0xFFFF6E9F),
  );
  static const lipsPlump = FaceFilterPreset(
    id: 'lips_plump', name: 'شفاه ممتلئة', emoji: '💄',
    description: 'تأثير لوني يبرز حدود الشفتين',
    accent: Color(0xFFE95D88),
  );

  static const values = <FaceFilterPreset>[
    off, puppy, cat, crown, hearts, butterfly, alien, cool, sparkle,
    sunglasses, beautyGlow,
    eyesBlue, eyesGreen, eyesHazel, eyesViolet, eyesBig, eyesSmall,
    noseSlim, noseButton, lipsGloss, lipsPlump,
  ];

  static FaceFilterPreset byId(String id) =>
      values.firstWhere((preset) => preset.id == id, orElse: () => off);
}
