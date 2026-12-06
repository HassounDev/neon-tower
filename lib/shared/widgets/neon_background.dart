import 'package:flutter/material.dart';

import '../theme/neon_colors.dart';

/// Night-sky gradient behind every screen.
class NeonBackground extends StatelessWidget {
  const NeonBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [NeonColors.backgroundTop, NeonColors.background],
        ),
      ),
      child: child,
    );
  }
}
