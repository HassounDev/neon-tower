/// Something that happened during a run. The engine emits events; sound,
/// haptics, effects, rewards and missions react to them, so the engine itself
/// has no side effects.
sealed class GameEvent {
  const GameEvent();
}

/// The run started (first tap).
final class RunStarted extends GameEvent {
  const RunStarted();
}

/// A block landed on the tower.
final class BlockPlaced extends GameEvent {
  const BlockPlaced({
    required this.level,
    required this.perfect,
    required this.combo,
    required this.points,
    required this.placedWidth,
    required this.cutWidth,
    required this.center,
  });

  final int level;
  final bool perfect;

  /// Consecutive perfects including this one (0 when not perfect).
  final int combo;
  final int points;
  final double placedWidth;

  /// Width cut off and dropped (0 for a perfect).
  final double cutWidth;

  /// Horizontal centre of the placed block (effects).
  final double center;
}

/// A perfect combo made the tower wider again.
final class TowerRegrew extends GameEvent {
  const TowerRegrew({required this.width});

  final double width;
}

/// The block missed the tower: the run is over.
final class RunFailed extends GameEvent {
  const RunFailed();
}

/// The level's target height was reached.
final class TargetReached extends GameEvent {
  const TargetReached();
}

/// The player used Second Chance: the run continues after a miss.
final class RunRevived extends GameEvent {
  const RunRevived({required this.width, this.count = 1});

  /// Width of the widened top platform (and of the next block).
  final double width;

  /// Second Chances used so far in this run, including this one.
  final int count;
}
