import 'dart:math';

import '../../gameplay/domain/run_result.dart';

/// Lifetime statistics across all modes.
class PlayerStats {
  const PlayerStats({
    required this.runs,
    required this.blocks,
    required this.perfects,
    required this.bestCombo,
    required this.playTime,
  });

  static const zero = PlayerStats(
    runs: 0,
    blocks: 0,
    perfects: 0,
    bestCombo: 0,
    playTime: Duration.zero,
  );

  final int runs;
  final int blocks;
  final int perfects;
  final int bestCombo;
  final Duration playTime;

  /// Share of placed blocks that were perfect (0–1).
  double get perfectRate => blocks == 0 ? 0 : perfects / blocks;

  PlayerStats withRun(RunResult run) => PlayerStats(
    runs: runs + 1,
    blocks: blocks + run.height,
    perfects: perfects + run.perfects,
    bestCombo: max(bestCombo, run.maxCombo),
    playTime: playTime + run.duration,
  );

  /// Statistics of two installations together.
  PlayerStats operator +(PlayerStats other) => PlayerStats(
    runs: runs + other.runs,
    blocks: blocks + other.blocks,
    perfects: perfects + other.perfects,
    bestCombo: max(bestCombo, other.bestCombo),
    playTime: playTime + other.playTime,
  );

  Map<String, Object> toJson() => {
    'runs': runs,
    'blocks': blocks,
    'perfects': perfects,
    'bestCombo': bestCombo,
    'playTimeMs': playTime.inMilliseconds,
  };

  /// Missing or invalid fields read as 0.
  static PlayerStats fromJson(Map<String, Object?> json) {
    int read(String key) {
      final value = json[key];
      return value is int && value >= 0 ? value : 0;
    }

    return PlayerStats(
      runs: read('runs'),
      blocks: read('blocks'),
      perfects: read('perfects'),
      bestCombo: read('bestCombo'),
      playTime: Duration(milliseconds: read('playTimeMs')),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PlayerStats &&
      other.runs == runs &&
      other.blocks == blocks &&
      other.perfects == perfects &&
      other.bestCombo == bestCombo &&
      other.playTime == playTime;

  @override
  int get hashCode => Object.hash(runs, blocks, perfects, bestCombo, playTime);
}

abstract interface class PlayerStatsRepository {
  /// What was played on this installation.
  PlayerStats load();
  Future<void> save(PlayerStats stats);

  /// What the account played on other installations.
  PlayerStats loadOthers();
  Future<void> saveOthers(PlayerStats stats);
}
