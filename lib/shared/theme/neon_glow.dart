import 'package:flutter/painting.dart';

/// Glow effects shared by widgets and (later) the game painter.
abstract final class NeonGlow {
  /// Two-layer outer glow for boxes: a tight bright halo and a wide soft one.
  static List<BoxShadow> box(Color color, {double intensity = 1}) => [
    BoxShadow(
      color: color.withValues(alpha: 0.55 * intensity),
      blurRadius: 12 * intensity,
    ),
    BoxShadow(
      color: color.withValues(alpha: 0.25 * intensity),
      blurRadius: 32 * intensity,
      spreadRadius: 2 * intensity,
    ),
  ];

  /// Glow for text (titles, scores).
  static List<Shadow> text(Color color, {double intensity = 1}) => [
    Shadow(color: color.withValues(alpha: 0.8), blurRadius: 8 * intensity),
    Shadow(color: color.withValues(alpha: 0.4), blurRadius: 24 * intensity),
  ];
}
