import 'package:flutter/material.dart';

/// Typography on the platform font (San Francisco on iOS): no bundled font
/// until a licensed display face is chosen.
abstract final class NeonTypography {
  static TextTheme textTheme(Color onSurface, Color secondary) {
    TextStyle style(double size, FontWeight weight, {double spacing = 0}) =>
        TextStyle(
          fontSize: size,
          fontWeight: weight,
          letterSpacing: spacing,
          color: onSurface,
          height: 1.2,
        );

    return TextTheme(
      // Game title and big scores.
      displayLarge: style(48, FontWeight.w900, spacing: 6),
      displayMedium: style(36, FontWeight.w900, spacing: 4),
      displaySmall: style(28, FontWeight.w800, spacing: 3),
      headlineMedium: style(24, FontWeight.w800, spacing: 2),
      titleLarge: style(20, FontWeight.w700, spacing: 1.5),
      titleMedium: style(16, FontWeight.w700, spacing: 1),
      bodyLarge: style(16, FontWeight.w500),
      bodyMedium: style(14, FontWeight.w500).copyWith(color: secondary),
      // Buttons: uppercase arcade labels.
      labelLarge: style(16, FontWeight.w800, spacing: 2.5),
      labelMedium: style(13, FontWeight.w700, spacing: 1.5),
    );
  }
}
