import 'package:flutter/material.dart';

/// Natural-looking skin tone preview tints. They are color grades, not
/// classifications of a person's identity or natural complexion.
class SkinTonePreset {
  const SkinTonePreset({
    required this.id,
    required this.name,
    required this.color,
    required this.description,
  });

  final String id;
  final String name;
  final Color color;
  final String description;
}

abstract final class SkinToneCatalog {
  static const off = SkinTonePreset(
    id: 'off', name: 'إيقاف', color: Color(0x00000000),
    description: 'بدون تلوين للبشرة',
  );
  static const natural = SkinTonePreset(
    id: 'natural', name: 'طبيعي', color: Color(0xFFFFD1B0),
    description: 'دفء طبيعي خفيف',
  );
  static const ivory = SkinTonePreset(
    id: 'ivory', name: 'عاجي', color: Color(0xFFFFE6D2),
    description: 'درجة عاجية ناعمة',
  );
  static const fair = SkinTonePreset(
    id: 'fair', name: 'فاتح', color: Color(0xFFFFD9C2),
    description: 'تفتيح لوني لطيف',
  );
  static const rosy = SkinTonePreset(
    id: 'rosy', name: 'وردي', color: Color(0xFFFFA6A1),
    description: 'لمسة وردية دافئة',
  );
  static const honey = SkinTonePreset(
    id: 'honey', name: 'عسلي', color: Color(0xFFD99A58),
    description: 'درجة عسلية',
  );
  static const golden = SkinTonePreset(
    id: 'golden', name: 'ذهبي', color: Color(0xFFE7AE43),
    description: 'إشراقة ذهبية',
  );
  static const olive = SkinTonePreset(
    id: 'olive', name: 'زيتوني', color: Color(0xFFB88C55),
    description: 'درجة زيتونية',
  );
  static const wheat = SkinTonePreset(
    id: 'wheat', name: 'قمحي', color: Color(0xFFC98D61),
    description: 'درجة قمحية دافئة',
  );
  static const bronze = SkinTonePreset(
    id: 'bronze', name: 'برونزي', color: Color(0xFFB97843),
    description: 'لمعة برونزية',
  );
  static const tan = SkinTonePreset(
    id: 'tan', name: 'سمرة', color: Color(0xFF9A603D),
    description: 'درجة سمراء دافئة',
  );
  static const deepTan = SkinTonePreset(
    id: 'deep_tan', name: 'سمرة داكنة', color: Color(0xFF70452F),
    description: 'درجة سمراء داكنة',
  );
  static const cocoa = SkinTonePreset(
    id: 'cocoa', name: 'كاكاو', color: Color(0xFF543326),
    description: 'درجة كاكاو عميقة',
  );

  static const values = <SkinTonePreset>[
    off, natural, ivory, fair, rosy, honey, golden, olive,
    wheat, bronze, tan, deepTan, cocoa,
  ];

  static SkinTonePreset byId(String id) =>
      values.firstWhere((tone) => tone.id == id, orElse: () => natural);
}
