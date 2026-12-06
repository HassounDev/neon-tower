import '../../gameplay/domain/game_rules.dart';

/// Endless mode: no target; speed keeps rising to a high cap.
abstract final class InfinityMode {
  static const rules = GameRules(
    startWidth: 50,
    baseSpeed: 36,
    speedPerBlock: 1.2,
    maxSpeed: 135,
    perfectTolerance: 1.6,
  );
}

/// Persists the best Infinity score.
abstract interface class BestScoreRepository {
  int load();
  Future<void> save(int score);
}
