import 'package:flutter/painting.dart';

import '../../../core/l10n/l10n.dart';
import '../../../shared/theme/neon_colors.dart';

/// Name and colours of a world (1-based).
class WorldTheme {
  const WorldTheme._(this.accent, this.palette);

  final Color accent;

  /// Block colours of the world's towers.
  final List<Color> palette;

  static const _themes = [
    WorldTheme._(NeonColors.cyan, [
      NeonColors.cyan,
      NeonColors.violet,
      NeonColors.gem,
    ]),
    WorldTheme._(NeonColors.magenta, [
      NeonColors.magenta,
      NeonColors.violet,
      NeonColors.coin,
    ]),
    WorldTheme._(NeonColors.lime, [
      NeonColors.lime,
      NeonColors.gem,
      NeonColors.cyan,
      NeonColors.magenta,
    ]),
  ];

  static WorldTheme of(int world) =>
      _themes[(world - 1).clamp(0, _themes.length - 1)];

  static String nameOf(AppLocalizations l10n, int world) => switch (world) {
    1 => l10n.worldNeonCity,
    2 => l10n.worldLaserHarbor,
    _ => l10n.worldQuantumCore,
  };
}
