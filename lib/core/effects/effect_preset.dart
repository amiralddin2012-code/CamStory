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

  /// Blend this look with the neutral identity matrix.
  /// 0.0 keeps the source unchanged; 1.0 applies the full preset.
  List<double> matrixAt(double intensity) {
    final amount = intensity.clamp(0.0, 1.0).toDouble();
    const identity = <double>[
      1, 0, 0, 0, 0,
      0, 1, 0, 0, 0,
      0, 0, 1, 0, 0,
      0, 0, 0, 1, 0,
    ];
    return List<double>.generate(
      20,
      (index) => identity[index] +
          (matrix[index] - identity[index]) * amount,
      growable: false,
    );
  }

  ColorFilter colorFilterAt(double intensity) =>
      ColorFilter.matrix(matrixAt(intensity));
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

  static const cinematic = EffectPreset(
    id: 'cinematic',
    name: 'Cinematic',
    description: 'Deeper contrast with cool shadows and warm highlights.',
    matrix: <double>[
      1.12, 0.02, -0.02, 0, 3,
      0, 1.02, 0.01, 0, 1,
      0.02, 0.04, 1.08, 0, 2,
      0, 0, 0, 1, 0,
    ],
  );

  static const vivid = EffectPreset(
    id: 'vivid',
    name: 'Vivid',
    description: 'Stronger color separation and lively midtones.',
    matrix: <double>[
      1.18, -0.08, -0.08, 0, 0,
      -0.05, 1.12, -0.05, 0, 0,
      -0.04, -0.04, 1.16, 0, 0,
      0, 0, 0, 1, 0,
    ],
  );

  static const rose = EffectPreset(
    id: 'rose',
    name: 'Rose',
    description: 'Soft rose warmth for portraits and lifestyle shots.',
    matrix: <double>[
      1.08, 0.03, 0.01, 0, 4,
      0.02, 0.98, 0.01, 0, 1,
      0.01, 0.01, 1.04, 0, 4,
      0, 0, 0, 1, 0,
    ],
  );

  static const faded = EffectPreset(
    id: 'faded',
    name: 'Faded',
    description: 'Soft lifted blacks and restrained saturation.',
    matrix: <double>[
      0.90, 0.04, 0.03, 0, 16,
      0.03, 0.90, 0.03, 0, 16,
      0.02, 0.04, 0.88, 0, 18,
      0, 0, 0, 1, 0,
    ],
  );

  static const soft = EffectPreset(
    id: 'soft',
    name: 'Soft',
    description: 'Gentle low-contrast pastel finish.',
    matrix: <double>[
      0.94, 0.03, 0.03, 0, 9,
      0.03, 0.94, 0.03, 0, 9,
      0.03, 0.03, 0.94, 0, 9,
      0, 0, 0, 1, 0,
    ],
  );

  static const teal = EffectPreset(
    id: 'teal',
    name: 'Teal & Gold',
    description: 'Teal shadows with warm highlights.',
    matrix: <double>[
      1.08, 0.02, -0.04, 0, 2,
      0.01, 1.00, 0.02, 0, 1,
      -0.02, 0.08, 1.08, 0, 2,
      0, 0, 0, 1, 0,
    ],
  );

  static const noir = EffectPreset(
    id: 'noir',
    name: 'Noir',
    description: 'High-contrast black and white.',
    matrix: <double>[
      0.30, 0.59, 0.11, 0, -12,
      0.30, 0.59, 0.11, 0, -12,
      0.30, 0.59, 0.11, 0, -12,
      0, 0, 0, 1, 0,
    ],
  );

  static const pastel = EffectPreset(
    id: 'pastel',
    name: 'Pastel',
    description: 'Bright airy colors with softened contrast.',
    matrix: <double>[
      0.92, 0.04, 0.04, 0, 13,
      0.04, 0.92, 0.04, 0, 13,
      0.04, 0.04, 0.92, 0, 13,
      0, 0, 0, 1, 0,
    ],
  );

  static const values = <EffectPreset>[
    neutral,
    golden,
    cool,
    mono,
    vintage,
    cinematic,
    vivid,
    rose,
    faded,
    soft,
    teal,
    noir,
    pastel,
  ];

  static EffectPreset byId(String id) =>
      values.firstWhere((preset) => preset.id == id, orElse: () => neutral);
}
