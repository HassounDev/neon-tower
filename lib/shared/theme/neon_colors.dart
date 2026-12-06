import 'package:flutter/painting.dart';

/// NEON TOWER palette: deep night background, saturated neon accents.
///
/// Widgets use the [ColorScheme] built from these tokens (see `AppTheme`);
/// direct use is reserved for game rendering and currency accents.
abstract final class NeonColors {
  // --- Backgrounds -----------------------------------------------------------
  static const background = Color(0xFF07060F);
  static const backgroundTop = Color(0xFF140B2E);
  static const surface = Color(0xFF120F24);
  static const surfaceRaised = Color(0xFF1C1836);

  // --- Neon accents ----------------------------------------------------------
  static const cyan = Color(0xFF00F0FF);
  static const magenta = Color(0xFFFF2BD6);
  static const violet = Color(0xFF8A5CFF);
  static const lime = Color(0xFFB6FF3B);

  // --- Currencies --------------------------------------------------------------
  static const coin = Color(0xFFFFD84D);
  static const gem = Color(0xFF4DFFC3);

  // --- Text / state ------------------------------------------------------------
  static const textPrimary = Color(0xFFF4F2FF);
  static const textSecondary = Color(0xFFA9A3C9);
  static const danger = Color(0xFFFF4D6A);

  /// Block colours cycled up the tower (Phase 2 rendering).
  static const blockCycle = [cyan, violet, magenta, lime, coin];
}
