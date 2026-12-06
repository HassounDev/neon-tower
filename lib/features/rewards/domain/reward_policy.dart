import '../../gameplay/domain/run_result.dart';
import '../../wallet/domain/economy_config.dart';
import '../../wallet/domain/wallet.dart';

/// A ledger line to credit (once, under [id]).
class RewardGrant {
  const RewardGrant({
    required this.id,
    required this.kind,
    required this.reward,
    required this.sourceRef,
  });

  final String id;
  final LedgerKind kind;
  final Reward reward;
  final String sourceRef;

  @override
  bool operator ==(Object other) =>
      other is RewardGrant &&
      other.id == id &&
      other.kind == kind &&
      other.reward == reward &&
      other.sourceRef == sourceRef;

  @override
  int get hashCode => Object.hash(id, kind, reward, sourceRef);

  @override
  String toString() => 'RewardGrant($id, $reward)';
}

/// What gameplay pays (docs/PHASE3_PLAN.md §4). Pure: the caller credits the
/// grants through the wallet, whose deterministic ids make one-time rewards
/// impossible to collect twice.
class RewardPolicy {
  const RewardPolicy(this.config);

  final EconomyConfig config;

  /// Coins for any finished run: per block and per Perfect.
  RewardGrant run(
    RunResult result, {
    required String runId,
    required String mode,
  }) => RewardGrant(
    id: 'run:$runId',
    kind: LedgerKind.reward,
    reward: Reward(
      coins:
          result.height * config.coinsPerBlock +
          result.perfects * config.coinsPerPerfect,
    ),
    sourceRef: mode,
  );

  /// First completion, each newly earned star, and the first 3-star result.
  List<RewardGrant> level({
    required String levelId,
    required int world,
    required int previousStars,
    required int newStars,
  }) {
    if (newStars <= previousStars) return const [];
    return [
      if (previousStars == 0)
        RewardGrant(
          id: LedgerIds.levelFirstClear(levelId),
          kind: LedgerKind.reward,
          reward: Reward(coins: config.levelFirstClearCoinsPerWorld * world),
          sourceRef: levelId,
        ),
      for (var star = previousStars + 1; star <= newStars; star++)
        RewardGrant(
          id: LedgerIds.levelStar(levelId, star),
          kind: LedgerKind.reward,
          reward: Reward(coins: config.levelStarCoins),
          sourceRef: levelId,
        ),
      if (newStars == 3)
        RewardGrant(
          id: LedgerIds.levelThreeStars(levelId),
          kind: LedgerKind.reward,
          reward: Reward(gems: config.levelThreeStarGems),
          sourceRef: levelId,
        ),
    ];
  }

  /// Every milestone reached so far (already-paid ones are skipped by the
  /// wallet).
  List<RewardGrant> milestones({
    required int infinityBest,
    required int totalStars,
  }) => [
    for (final m in config.infinityMilestones)
      if (infinityBest >= m.threshold)
        RewardGrant(
          id: LedgerIds.milestone('infinity:${m.threshold}'),
          kind: LedgerKind.milestone,
          reward: m.reward,
          sourceRef: 'infinityBest>=${m.threshold}',
        ),
    for (final m in config.starMilestones)
      if (totalStars >= m.threshold)
        RewardGrant(
          id: LedgerIds.milestone('stars:${m.threshold}'),
          kind: LedgerKind.milestone,
          reward: m.reward,
          sourceRef: 'stars>=${m.threshold}',
        ),
  ];
}
