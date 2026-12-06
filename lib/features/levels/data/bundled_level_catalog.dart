import 'dart:math';

import '../domain/level_catalog.dart';
import '../domain/level_definition.dart';

/// Tuning of one world: values interpolate from the first to the last level.
class _WorldTuning {
  const _WorldTuning({
    required this.targets,
    required this.widths,
    required this.speeds,
    required this.speedPerBlock,
    required this.maxSpeed,
    required this.tolerances,
  });

  final (int, int) targets;
  final (double, double) widths;
  final (double, double) speeds;
  final double speedPerBlock;
  final double maxSpeed;
  final (double, double) tolerances;
}

/// Three worlds of ten levels, bundled with the app (Remote Config may tune
/// them in Phase 4). Ids are permanent: saved stars refer to them.
///
/// 1 Neon City: learn the timing; generous tolerance, slow blocks.
/// 2 Laser Harbor: taller towers, faster, narrower start.
/// 3 Quantum Core: tall, fast, tight tolerance.
abstract final class BundledLevelCatalog {
  static const levelsPerWorld = 10;

  static const _worlds = [
    _WorldTuning(
      targets: (8, 17),
      widths: (56, 50),
      speeds: (30, 44),
      speedPerBlock: 0.8,
      maxSpeed: 70,
      tolerances: (2.4, 1.8),
    ),
    _WorldTuning(
      targets: (14, 26),
      widths: (50, 44),
      speeds: (42, 60),
      speedPerBlock: 1.2,
      maxSpeed: 95,
      tolerances: (1.9, 1.4),
    ),
    _WorldTuning(
      targets: (20, 38),
      widths: (46, 38),
      speeds: (55, 78),
      speedPerBlock: 1.6,
      maxSpeed: 125,
      tolerances: (1.5, 1.1),
    ),
  ];

  static LevelCatalog build() => LevelCatalog([
    for (var w = 0; w < _worlds.length; w++)
      for (var n = 0; n < levelsPerWorld; n++) _level(w, n),
  ]);

  static LevelDefinition _level(int worldIndex, int n) {
    final tuning = _worlds[worldIndex];
    final t = n / (levelsPerWorld - 1);
    double lerp((double, double) range) => range.$1 + (range.$2 - range.$1) * t;
    final target =
        (tuning.targets.$1 + (tuning.targets.$2 - tuning.targets.$1) * t)
            .round();
    return LevelDefinition(
      id: LevelDefinition.idFor(worldIndex + 1, n + 1),
      world: worldIndex + 1,
      number: n + 1,
      targetHeight: target,
      startWidth: lerp(tuning.widths),
      baseSpeed: lerp(tuning.speeds),
      speedPerBlock: tuning.speedPerBlock,
      maxSpeed: tuning.maxSpeed,
      perfectTolerance: lerp(tuning.tolerances),
      twoStarPerfects: max(1, (target * 0.3).ceil()),
      threeStarPerfects: max(1, (target * 0.6).ceil()),
    );
  }
}
