import 'package:flutter/material.dart';

/// A non-destructive color-matrix look that can be previewed over the camera
/// and reused when rendering still images.
class EffectPreset {
  const EffectPreset({
    required this.id,
    required this.name,
    required this.description,
    required this.matrix,
  });

  final String id;
  final String name;
  final String description;

  /// Flutter ColorFilter matrix: 4 rows x 5 columns (20 values).
  final List<double> matrix;

  ColorFilter get colorFilter => ColorFilter.matrix(matrix);
}

abstract final class EffectCatalog {
  static const neutral = EffectPreset(
    id: 'neutral',
    name: 'Natural',
    description: 'Balanced original colors.',
    matrix: <double>[
      1, 0, 0, 0, 0,
      0, 1, 0, 0, 0,
      0, 0, 1, 0, 0,
      0, 0, 0, 1, 0,
    ],
  );

  static const golden = EffectPreset(
    id: 'golden',
    name: 'Golden',
    description: 'Warm highlights and gentle contrast.',
    matrix: <double>[
      1.08, 0.02, 0, 0, 5,
      0.01, 1.02, 0, 0, 2,
      0, 0.01, 0.91, 0, 0,
      0, 0, 0, 1, 0,
    ],
  );

  static const cool = EffectPreset(
    id: 'cool',
    name: 'Cool',
    description: 'Cooler blue shadows.',
    matrix: <double>[
      0.94, 0, 0, 0, 0,
      0, 1.01, 0, 0, 0,
      0, 0.02, 1.12, 0, 4,
      0, 0, 0, 1, 0,
    ],
  );

  static const mono = EffectPreset(
    id: 'mono',
    name: 'Mono',
    description: 'Classic monochrome.',
    matrix: <double>[
      0.2126, 0.7152, 0.0722, 0, 0,
      0.2126, 0.7152, 0.0722, 0, 0,
      0.2126, 0.7152, 0.0722, 0, 0,
      0, 0, 0, 1, 0,
    ],
  );

  static const vintage = EffectPreset(
    id: 'vintage',
    name: 'Vintage',
    description: 'Muted tones with a warm faded finish.',
    matrix: <double>[
      0.88, 0.08, 0.02, 0, 12,
      0.04, 0.88, 0.04, 0, 7,
      0.02, 0.08, 0.78, 0, 2,
      0, 0, 0, 1, 0,
    ],
  );

  static const values = <EffectPreset>[
    neutral,
    golden,
    cool,
    mono,
    vintage,
  ];

  static EffectPreset byId(String id) =>
      values.firstWhere((preset) => preset.id == id, orElse: () => neutral);
}
