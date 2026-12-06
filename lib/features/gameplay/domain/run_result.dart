/// Summary of a finished run (failed or completed).
class RunResult {
  const RunResult({
    required this.height,
    required this.score,
    required this.perfects,
    required this.maxCombo,
    required this.completed,
    required this.duration,
  });

  /// Blocks placed on top of the base.
  final int height;
  final int score;
  final int perfects;
  final int maxCombo;

  /// The level target was reached (always false in Infinity Mode).
  final bool completed;
  final Duration duration;

  @override
  bool operator ==(Object other) =>
      other is RunResult &&
      other.height == height &&
      other.score == score &&
      other.perfects == perfects &&
      other.maxCombo == maxCombo &&
      other.completed == completed &&
      other.duration == duration;

  @override
  int get hashCode =>
      Object.hash(height, score, perfects, maxCombo, completed, duration);

  @override
  String toString() =>
      'RunResult(height $height, score $score, perfects $perfects, '
      'maxCombo $maxCombo, completed $completed)';
}
