import 'package:flutter/material.dart';

class CountdownOverlay extends StatelessWidget {
  const CountdownOverlay({super.key, required this.value});

  final int value;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.black54,
      child: Center(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          transitionBuilder: (child, animation) =>
              ScaleTransition(scale: animation, child: child),
          child: Text(
            '$value',
            key: ValueKey(value),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 180,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }
}
