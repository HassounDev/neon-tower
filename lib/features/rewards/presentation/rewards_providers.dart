import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/time/clock.dart';
import '../../../infrastructure/storage/shared_preferences_provider.dart';
import '../../gameplay/domain/run_result.dart';
import '../../wallet/domain/economy_config.dart';
import '../../wallet/presentation/wallet_providers.dart';
import '../data/shared_prefs_daily_reward_repository.dart';
import '../domain/daily_reward.dart';
import '../domain/reward_policy.dart';

final rewardPolicyProvider = Provider<RewardPolicy>(
  (ref) => RewardPolicy(ref.watch(economyConfigProvider)),
);

/// Credits run, level and milestone rewards; returns what was actually paid
/// now (one-time rewards already collected count as zero).
class RunRewards {
  RunRewards(this._ref);

  final Ref _ref;

  Future<Reward> _pay(List<RewardGrant> grants) async {
    final wallet = _ref.read(walletServiceProvider);
    var total = Reward.none;
    for (final grant in grants) {
      final paid = await wallet.grant(
        id: grant.id,
        kind: grant.kind,
        reward: grant.reward,
        sourceRef: grant.sourceRef,
      );
      if (paid) total = total + grant.reward;
    }
    return total;
  }

  /// After a level run. [previousStars] / [newStars] are the saved stars
  /// before and after recording this run.
  Future<Reward> forLevel({
    required RunResult result,
    required String levelId,
    required int world,
    required int previousStars,
    required int newStars,
    required int infinityBest,
    required int totalStars,
  }) {
    final policy = _ref.read(rewardPolicyProvider);
    return _pay([
      policy.run(
        result,
        runId: _ref.read(idGeneratorProvider)(),
        mode: levelId,
      ),
      ...policy.level(
        levelId: levelId,
        world: world,
        previousStars: previousStars,
        newStars: newStars,
      ),
      if (!result.revived)
        ...policy.milestones(
          infinityBest: infinityBest,
          totalStars: totalStars,
        ),
    ]);
  }

  /// After an Infinity run.
  Future<Reward> forInfinity({
    required RunResult result,
    required int infinityBest,
    required int totalStars,
  }) {
    final policy = _ref.read(rewardPolicyProvider);
    return _pay([
      policy.run(
        result,
        runId: _ref.read(idGeneratorProvider)(),
        mode: 'infinity',
      ),
      if (!result.revived)
        ...policy.milestones(
          infinityBest: infinityBest,
          totalStars: totalStars,
        ),
    ]);
  }
}

final runRewardsProvider = Provider<RunRewards>(RunRewards.new);

// --- Daily reward -------------------------------------------------------------

final dailyRewardRepositoryProvider = Provider<DailyRewardRepository>(
  (ref) =>
      SharedPrefsDailyRewardRepository(ref.watch(sharedPreferencesProvider)),
);

final dailyRewardCalendarProvider = Provider<DailyRewardCalendar>(
  (ref) => DailyRewardCalendar(ref.watch(economyConfigProvider)),
);

final dailyRewardControllerProvider =
    NotifierProvider<DailyRewardController, DailyRewardState>(
      DailyRewardController.new,
    );

class DailyRewardController extends Notifier<DailyRewardState> {
  @override
  DailyRewardState build() => ref.watch(dailyRewardRepositoryProvider).load();

  /// Back to a new player's state (account deletion).
  Future<void> reset() async {
    state = DailyRewardState.initial;
    await ref.read(dailyRewardRepositoryProvider).save(state);
  }

  /// Takes over a claim made with the same account elsewhere.
  Future<void> adopt(String lastClaim, int streak) async {
    final next = state.mergedWith(
      DailyRewardState(lastClaim: lastClaim, streak: streak.clamp(1, 7)),
    );
    if (next == state) return;
    state = next;
    await ref.read(dailyRewardRepositoryProvider).save(next);
  }

  DailyRewardStatus get status => ref
      .read(dailyRewardCalendarProvider)
      .status(state, ref.read(clockProvider)());

  /// Claims today's reward; returns it, or null when not available.
  Future<Reward?> claim() async {
    final claimed = ref
        .read(dailyRewardCalendarProvider)
        .claim(state, ref.read(clockProvider)());
    if (claimed == null) return null;
    final (next, grant) = claimed;
    // The ledger id `daily:<date>` makes a double claim impossible even if
    // two taps race.
    final paid = await ref
        .read(walletServiceProvider)
        .grant(
          id: grant.id,
          kind: grant.kind,
          reward: grant.reward,
          sourceRef: grant.sourceRef,
        );
    state = next;
    await ref.read(dailyRewardRepositoryProvider).save(next);
    return paid ? grant.reward : null;
  }
}

/// Today's status, rebuilt when the state changes.
final dailyRewardStatusProvider = Provider<DailyRewardStatus>((ref) {
  final state = ref.watch(dailyRewardControllerProvider);
  return ref
      .watch(dailyRewardCalendarProvider)
      .status(state, ref.watch(clockProvider)());
});
