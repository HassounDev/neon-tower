import 'package:flutter/material.dart';

import '../theme/neon_colors.dart';
import '../theme/neon_glow.dart';

/// 0–[max] stars; earned stars glow.
class StarRow extends StatelessWidget {
  const StarRow({super.key, required this.stars, this.max = 3, this.size = 16});

  final int stars;
  final int max;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$stars / $max',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < max; i++)
            Icon(
              i < stars ? Icons.star_rounded : Icons.star_outline_rounded,
              size: size,
              color: i < stars ? NeonColors.coin : NeonColors.textSecondary,
              shadows: i < stars
                  ? NeonGlow.text(NeonColors.coin, intensity: 0.5)
                  : null,
            ),
        ],
      ),
    );
  }
}
