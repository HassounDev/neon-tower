import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'neon_colors.dart';
import 'neon_spacing.dart';
import 'neon_typography.dart';

/// The game uses one dark neon theme (no light mode).
abstract final class AppTheme {
  static ThemeData dark() {
    const scheme = ColorScheme.dark(
      primary: NeonColors.cyan,
      onPrimary: NeonColors.background,
      secondary: NeonColors.magenta,
      onSecondary: NeonColors.background,
      tertiary: NeonColors.violet,
      onTertiary: NeonColors.textPrimary,
      surface: NeonColors.surface,
      onSurface: NeonColors.textPrimary,
      onSurfaceVariant: NeonColors.textSecondary,
      surfaceContainerHighest: NeonColors.surfaceRaised,
      error: NeonColors.danger,
      onError: NeonColors.background,
      outline: NeonColors.violet,
    );
    final text = NeonTypography.textTheme(
      scheme.onSurface,
      scheme.onSurfaceVariant,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: NeonColors.background,
      textTheme: text,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        foregroundColor: scheme.onSurface,
        titleTextStyle: text.titleLarge,
        systemOverlayStyle: SystemUiOverlayStyle.light,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? NeonColors.cyan
              : NeonColors.textSecondary,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? NeonColors.cyan.withValues(alpha: 0.35)
              : NeonColors.surfaceRaised,
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: scheme.primary,
        titleTextStyle: text.bodyLarge,
        minVerticalPadding: NeonSpacing.md,
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outline.withValues(alpha: 0.25),
        thickness: 1,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: NeonColors.cyan,
      ),
    );
  }
}
