import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_litert/flutter_litert.dart' show CoverFitTransform;

/// Blurs the camera backdrop while cutting the detected person out of the
/// blur layer using the ML Kit confidence mask.
class BackgroundBlurOverlay extends StatelessWidget {
  const BackgroundBlurOverlay({
    super.key,
    required this.mask,
    required this.sigma,
    this.mirror = false,
  });

  final ui.Image mask;
  final double sigma;
  final bool mirror;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: ClipRect(
        child: ShaderMask(
          blendMode: BlendMode.dstOut,
          shaderCallback: (bounds) {
            final transform = CoverFitTransform.cover(
              sourceWidth: mask.width.toDouble(),
              sourceHeight: mask.height.toDouble(),
              viewWidth: bounds.width,
              viewHeight: bounds.height,
              mirror: mirror,
            );
            final inverseScale = 1 / transform.scale;
            final translateX = mirror
                ? mask.width + transform.offsetX * inverseScale
                : -transform.offsetX * inverseScale;
            final translateY = -transform.offsetY * inverseScale;
            final matrix = Float64List.fromList(<double>[
              mirror ? -inverseScale : inverseScale, 0, 0, 0,
              0, inverseScale, 0, 0,
              0, 0, 1, 0,
              translateX, translateY, 0, 1,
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
