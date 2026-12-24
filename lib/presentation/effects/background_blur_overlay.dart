import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Blurs the camera backdrop while cutting the detected person out of the
/// blur layer using the ML Kit confidence mask.
class BackgroundBlurOverlay extends StatelessWidget {
  const BackgroundBlurOverlay({
    super.key,
    required this.mask,
    required this.sigma,
  });

  final ui.Image mask;
  final double sigma;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: ClipRect(
        child: ShaderMask(
          blendMode: BlendMode.dstOut,
          shaderCallback: (bounds) {
            final sx = mask.width / bounds.width;
            final sy = mask.height / bounds.height;
            final matrix = Float64List.fromList(<double>[
              sx, 0, 0, 0,
              0, sy, 0, 0,
              0, 0, 1, 0,
              0, 0, 0, 1,
            ]);
            return ui.ImageShader(
              mask,
              ui.TileMode.clamp,
              ui.TileMode.clamp,
              matrix,
            );
          },
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
  }
}
