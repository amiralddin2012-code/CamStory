import 'package:flutter/material.dart';

import '../../core/effects/effect_preset.dart';

/// Applies a live, GPU-backed Flutter color matrix to any preview widget.
/// This is a color-look layer, not a face-aware beauty or AR tracking engine.
class EffectFilter extends StatelessWidget {
  const EffectFilter({
    super.key,
    required this.preset,
    required this.child,
  });

  final EffectPreset preset;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ColorFiltered(
      colorFilter: preset.colorFilter,
      child: child,
    );
  }
}
