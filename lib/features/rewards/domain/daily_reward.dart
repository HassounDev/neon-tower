import 'dart:math';

import '../../wallet/domain/economy_config.dart';
import '../../wallet/domain/wallet.dart';
import 'reward_policy.dart';

/// Saved daily-reward progress.
class DailyRewardState {
  const DailyRewardState({this.lastClaim, this.streak = 0});

  static const initial = DailyRewardState();

  /// Local calendar day of the last claim, `yyyy-mm-dd`.
  final String? lastClaim;

  /// Days claimed in the current 7-day cycle (1–7 after a claim).
  final int streak;

  /// Same rule as the server (functions/src/progress.ts): the latest claim
  /// counts, and continues the streak of a claim made the day before.
  DailyRewardState mergedWith(DailyRewardState other) {
    final mine = lastClaim;
    final theirs = other.lastClaim;
    if (mine == null) return other;
    if (theirs == null) return this;
    if (mine == theirs) return streak >= other.streak ? this : other;
    final (first, last) = mine.compareTo(theirs) < 0
        ? (this, other)
        : (other, this);
    final day = DateTime.tryParse('${first.lastClaim}T00:00:00Z');
    final next = day == null
        ? null
        : DailyRewardCalendar.dayKey(day.add(const Duration(days: 1)));
    return next == last.lastClaim
        ? DailyRewardState(
            lastClaim: last.lastClaim,
            streak: max(last.streak, first.streak % 7 + 1),
          )
        : last;
  }

  @override
  bool operator ==(Object other) =>
      other is DailyRewardState &&
      other.lastClaim == lastClaim &&
      other.streak == streak;

  @override
  int get hashCode => Object.hash(lastClaim, streak);
}

/// Today's daily reward.
class DailyRewardStatus {
  const DailyRewardStatus({
    required this.available,
    required this.dayIndex,
    required this.reward,
  });

  /// It can be claimed now.
  final bool available;

  /// 0–6: the day to claim (or claimed today) in the cycle.
  final int dayIndex;
  final Reward reward;
}

/// A 7-day cycle: claim once per local calendar day; missing a day restarts
/// at day 1; after day 7 the cycle starts again. A clock set back in time
/// never allows a second claim.
class DailyRewardCalendar {
  const DailyRewardCalendar(this.config);

  final EconomyConfig config;

  int get _days => config.dailyRewards.length;

  static String dayKey(DateTime local) =>
      '${local.year.toString().padLeft(4, '0')}-'
      '${local.month.toString().padLeft(2, '0')}-'
      '${local.day.toString().padLeft(2, '0')}';

  static String _previousDay(DateTime local) =>
      dayKey(DateTime(local.year, local.month, local.day - 1));

  DailyRewardStatus status(DailyRewardState state, DateTime now) {
    final local = now.toLocal();
    final today = dayKey(local);
    final last = state.lastClaim;
    if (last != null && last.compareTo(today) >= 0) {
      // Claimed today (or the clock went backwards): nothing to claim.
      final index = (state.streak - 1).clamp(0, _days - 1);
      return DailyRewardStatus(
        available: false,
        dayIndex: index,
        reward: config.dailyRewards[index],
      );
    }
    final continues = last == _previousDay(local);
    final index = continues ? state.streak % _days : 0;
    return DailyRewardStatus(
      available: true,
      dayIndex: index,
      reward: config.dailyRewards[index],
    );
  }

  /// The new state and the grant for today's claim; null if not available.
  (DailyRewardState, RewardGrant)? claim(DailyRewardState state, DateTime now) {
    final status = this.status(state, now);
    if (!status.available) return null;
    final today = dayKey(now.toLocal());
    return (
      DailyRewardState(lastClaim: today, streak: status.dayIndex + 1),
      RewardGrant(
        id: LedgerIds.daily(today),
        kind: LedgerKind.daily,
        reward: status.reward,
        sourceRef: 'day${status.dayIndex + 1}',
      ),
    );
  }
}

abstract interface class DailyRewardRepository {
  DailyRewardState load();
  Future<void> save(DailyRewardState state);
}
