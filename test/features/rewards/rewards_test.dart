import 'package:flutter_test/flutter_test.dart';
import 'package:neon_tower/features/gameplay/domain/run_result.dart';
import 'package:neon_tower/features/rewards/data/shared_prefs_daily_reward_repository.dart';
import 'package:neon_tower/features/rewards/domain/daily_reward.dart';
import 'package:neon_tower/features/rewards/domain/reward_policy.dart';
import 'package:neon_tower/features/rewards/presentation/rewards_providers.dart';
import 'package:neon_tower/features/wallet/domain/economy_config.dart';
import 'package:neon_tower/features/wallet/presentation/wallet_providers.dart';

import '../../helpers/test_app.dart';

RunResult run({
  int height = 20,
  int perfects = 5,
  bool completed = false,
  bool revived = false,
}) => RunResult(
  height: height,
  score: 0,
  perfects: perfects,
  maxCombo: 0,
  completed: completed,
  duration: Duration.zero,
  revived: revived,
);

void main() {
  const policy = RewardPolicy(EconomyConfig.defaults);

  group('reward policy', () {
    test('runs pay 1 coin per block and 2 per Perfect', () {
      final grant = policy.run(run(), runId: 'r1', mode: 'infinity');
      expect(grant.reward, const Reward(coins: 30));
      expect(grant.id, 'run:r1');
    });

    test('first clear, new stars and 3 stars pay once each', () {
      final grants = policy.level(
        levelId: 'w2-l03',
        world: 2,
        previousStars: 0,
        newStars: 3,
      );
      expect(grants.map((g) => g.id), [
        'level:w2-l03:first',
        'level:w2-l03:star1',
        'level:w2-l03:star2',
        'level:w2-l03:star3',
        'level:w2-l03:3stars',
      ]);
      expect(grants.first.reward, const Reward(coins: 100));
      expect(grants.last.reward, const Reward(gems: 2));
    });

    test('improving from 1 to 2 stars pays only the new star', () {
      final grants = policy.level(
        levelId: 'w1-l01',
        world: 1,
        previousStars: 1,
        newStars: 2,
      );
      expect(grants.map((g) => g.id), ['level:w1-l01:star2']);
      expect(
        policy.level(
          levelId: 'w1-l01',
          world: 1,
          previousStars: 2,
          newStars: 2,
        ),
        isEmpty,
      );
    });

    test('milestones are granted from thresholds', () {
      final grants = policy.milestones(infinityBest: 60, totalStars: 30);
      expect(grants.map((g) => g.id), [
        'milestone:infinity:25',
        'milestone:infinity:50',
        'milestone:stars:30',
      ]);
    });
  });

  group('daily reward calendar', () {
    const calendar = DailyRewardCalendar(EconomyConfig.defaults);
    DateTime day(int d, [int hour = 10]) => DateTime(2026, 12, d, hour);

    test('first claim is day 1, then once per day', () {
      var state = DailyRewardState.initial;
      expect(calendar.status(state, day(6)).available, isTrue);
      final (next, grant) = calendar.claim(state, day(6))!;
      expect(grant.id, 'daily:2026-12-06');
      expect(grant.reward, const Reward(coins: 100));
      state = next;
      expect(calendar.status(state, day(6, 23)).available, isFalse);
      expect(calendar.claim(state, day(6, 23)), isNull);
    });

    test('consecutive days advance; day 7 gives Gems; then it cycles', () {
      var state = DailyRewardState.initial;
      final rewards = <Reward>[];
      for (var d = 1; d <= 8; d++) {
        final (next, grant) = calendar.claim(state, day(d))!;
        rewards.add(grant.reward);
        state = next;
      }
      expect(rewards[6], const Reward(gems: 5));
      expect(rewards[7], const Reward(coins: 100), reason: 'cycle restarts');
    });

    test('missing a day restarts at day 1', () {
      var state = calendar.claim(DailyRewardState.initial, day(1))!.$1;
      state = calendar.claim(state, day(2))!.$1;
      expect(calendar.status(state, day(4)).dayIndex, 0);
    });

    test('setting the clock back never allows a second claim', () {
      final state = calendar.claim(DailyRewardState.initial, day(10))!.$1;
      expect(calendar.status(state, day(9)).available, isFalse);
    });

    test('month boundaries count as consecutive days', () {
      final state = calendar
          .claim(DailyRewardState.initial, DateTime(2026, 11, 30, 22))!
          .$1;
      expect(calendar.status(state, DateTime(2026, 12, 1, 8)).dayIndex, 1);
    });
  });

  group('integration with the wallet', () {
    test(
      'level rewards are paid once even if a run is recorded twice',
      () async {
        final container = testContainer(await testPreferences());
        addTearDown(container.dispose);
        final rewards = container.read(runRewardsProvider);
        final first = await rewards.forLevel(
          result: run(height: 8, perfects: 8, completed: true),
          levelId: 'w1-l01',
          world: 1,
          previousStars: 0,
          newStars: 3,
          infinityBest: 0,
          totalStars: 3,
        );
        // 8 + 16 run coins, 50 first clear, 75 stars, 2 gems.
        expect(first, const Reward(coins: 149, gems: 2));
        final again = await rewards.forLevel(
          result: run(height: 8, perfects: 8, completed: true),
          levelId: 'w1-l01',
          world: 1,
          previousStars: 0,
          newStars: 3,
          infinityBest: 0,
          totalStars: 3,
        );
        expect(again, const Reward(coins: 24), reason: 'only the run coins');
        final balance = await container
            .read(ledgerRepositoryProvider)
            .balance();
        expect(balance.coins, 173);
        expect(balance.gems, 2);
      },
    );

    test('revived runs unlock no milestones', () async {
      final container = testContainer(await testPreferences());
      addTearDown(container.dispose);
      final reward = await container
          .read(runRewardsProvider)
          .forInfinity(
            result: run(height: 60, perfects: 0, revived: true),
            infinityBest: 60,
            totalStars: 0,
          );
      expect(reward, const Reward(coins: 60));
    });

    test('daily claim pays, persists and cannot be repeated', () async {
      final prefs = await testPreferences();
      final container = testContainer(
        prefs,
        clock: () => DateTime(2026, 12, 6, 9),
      );
      addTearDown(container.dispose);
      final daily = container.read(dailyRewardControllerProvider.notifier);
      expect(await daily.claim(), const Reward(coins: 100));
      expect(await daily.claim(), isNull);
      expect(
        SharedPrefsDailyRewardRepository(prefs).load(),
        const DailyRewardState(lastClaim: '2026-12-06', streak: 1),
      );
      expect(container.read(dailyRewardStatusProvider).available, isFalse);
    });

    test('corrupted daily state reads as initial', () async {
      expect(
        SharedPrefsDailyRewardRepository(
          await testPreferences({
            SharedPrefsDailyRewardRepository.key:
                '{"lastClaim": "yesterday", "streak": 3}',
          }),
        ).load(),
        DailyRewardState.initial,
      );
    });
  });
}
