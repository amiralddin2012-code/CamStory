import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

class ResolutionSelector extends StatelessWidget {
  const ResolutionSelector({
    super.key,
    required this.current,
    required this.onChanged,
  });

  final ResolutionPreset current;
  final ValueChanged<ResolutionPreset> onChanged;

  static const presets = <(ResolutionPreset, String)>[
    (ResolutionPreset.low, '480p'),
    (ResolutionPreset.medium, '720p'),
    (ResolutionPreset.high, '1080p'),
    (ResolutionPreset.veryHigh, '1440p'),
    (ResolutionPreset.max, 'Max'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black54,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: presets.map((entry) {
          final selected = entry.$1 == current;
          return GestureDetector(
            onTap: () => onChanged(entry.$1),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: selected ? Colors.white : Colors.transparent,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                entry.$2,
                style: TextStyle(
                  color: selected ? Colors.black : Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
