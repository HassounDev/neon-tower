/// Tuning of one run. Pure data: levels and Infinity Mode build their own
/// rules; Remote Config can provide them later (Phase 4).
///
/// World units: the playfield is [worldWidth] wide, centred on x = 0; y grows
/// upwards from the top of the base platform (y = 0).
class GameRules {
  const GameRules({
    this.startWidth = 50,
    this.blockHeight = 8,
    this.worldWidth = 100,
    this.travel = 42,
    this.baseSpeed = 38,
    this.speedPerBlock = 1.4,
    this.maxSpeed = 120,
    this.perfectTolerance = 1.6,
    this.comboForGrowth = 3,
    this.growthAmount = 3,
    this.perfectBonusCap = 5,
    this.targetHeight,
    this.maxRevives = 3,
  }) : assert(startWidth > 0 && startWidth <= worldWidth),
       assert(blockHeight > 0),
       assert(travel > 0),
       assert(baseSpeed > 0 && maxSpeed >= baseSpeed),
       assert(perfectTolerance >= 0),
       assert(comboForGrowth > 0),
       assert(growthAmount >= 0),
       assert(targetHeight == null || targetHeight > 0),
       assert(maxRevives >= 0);

  /// Width of the base platform and of the first moving block.
  final double startWidth;
  final double blockHeight;
  final double worldWidth;

  /// The moving block's centre bounces between -travel and +travel.
  final double travel;

  /// Horizontal speed (units / s) of the first moving block…
  final double baseSpeed;

  /// …increased by this much for every placed block…
  final double speedPerBlock;

  /// …up to this cap.
  final double maxSpeed;

  /// Maximum misalignment (units) that still counts as a Perfect Stack: the
  /// block snaps exactly onto the one below.
  final double perfectTolerance;

  /// Every N consecutive perfects the tower regrows by [growthAmount], never
  /// wider than [startWidth].
  final int comboForGrowth;
  final double growthAmount;

  /// Bonus points of a perfect = min(combo, cap).
  final int perfectBonusCap;

  /// Blocks to place to complete a level; null = endless (Infinity Mode).
  final int? targetHeight;

  /// Second Chances allowed in one run (docs/GAMEPLAY.md).
  final int maxRevives;

  bool get isEndless => targetHeight == null;

  /// Speed after [placedBlocks] blocks.
  double speedAt(int placedBlocks) =>
      (baseSpeed + speedPerBlock * placedBlocks).clamp(baseSpeed, maxSpeed);

  GameRules copyWith({
    double? startWidth,
    double? baseSpeed,
    double? speedPerBlock,
    double? maxSpeed,
    double? perfectTolerance,
    int? Function()? targetHeight,
  }) => GameRules(
    startWidth: startWidth ?? this.startWidth,
    blockHeight: blockHeight,
    worldWidth: worldWidth,
    travel: travel,
    baseSpeed: baseSpeed ?? this.baseSpeed,
    speedPerBlock: speedPerBlock ?? this.speedPerBlock,
    maxSpeed: maxSpeed ?? this.maxSpeed,
    perfectTolerance: perfectTolerance ?? this.perfectTolerance,
    comboForGrowth: comboForGrowth,
    growthAmount: growthAmount,
    perfectBonusCap: perfectBonusCap,
    targetHeight: targetHeight == null ? this.targetHeight : targetHeight(),
    maxRevives: maxRevives,
  );
}
