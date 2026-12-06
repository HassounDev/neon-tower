import '../../gameplay/domain/game_rules.dart';
import '../../gameplay/domain/run_result.dart';

/// One level: build [targetHeight] blocks with the given tuning.
class LevelDefinition {
  const LevelDefinition({
    required this.id,
    required this.world,
    required this.number,
    required this.targetHeight,
    required this.startWidth,
    required this.baseSpeed,
    required this.speedPerBlock,
    required this.maxSpeed,
    required this.perfectTolerance,
    required this.twoStarPerfects,
    required this.threeStarPerfects,
  }) : assert(world >= 1 && number >= 1),
       assert(targetHeight > 0),
       assert(0 < twoStarPerfects && twoStarPerfects <= threeStarPerfects),
       assert(threeStarPerfects <= targetHeight);

  /// Stable id used for saved progress, e.g. `w1-l03`. Never rename.
  final String id;

  /// 1-based world and level-in-world numbers.
  final int world;
  final int number;

  final int targetHeight;
  final double startWidth;
  final double baseSpeed;
  final double speedPerBlock;
  final double maxSpeed;
  final double perfectTolerance;

  /// Perfect drops needed for 2 and 3 stars (completing gives 1 star).
  final int twoStarPerfects;
  final int threeStarPerfects;

  static String idFor(int world, int number) =>
      'w$world-l${number.toString().padLeft(2, '0')}';

  GameRules toRules() => GameRules(
    startWidth: startWidth,
    baseSpeed: baseSpeed,
    speedPerBlock: speedPerBlock,
    maxSpeed: maxSpeed,
    perfectTolerance: perfectTolerance,
    targetHeight: targetHeight,
  );

  /// 0 when the level was not completed, else 1–3.
  int starsFor(RunResult result) {
    if (!result.completed) return 0;
    if (result.perfects >= threeStarPerfects) return 3;
    if (result.perfects >= twoStarPerfects) return 2;
    return 1;
  }
}
