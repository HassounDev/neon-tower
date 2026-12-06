import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:neon_tower/features/ads/data/ads_state_repository.dart';
import 'package:neon_tower/features/ads/domain/ad_policy.dart';
import 'package:neon_tower/features/ads/domain/ads_config.dart';
import 'package:neon_tower/features/ads/domain/interstitial_pacing.dart';

import '../../helpers/test_app.dart';

Map<String, Object?> doc({
  bool enabled = true,
  bool rewarded = true,
  bool interstitial = true,
  Object every = 3,
  Object interval = 60,
  Object firstAfter = 3,
  Map<String, Object?>? units,
}) => {
  'schema_version': 1,
  'enabled': enabled,
  'rewarded_second_chance': rewarded,
  'interstitial': {
    'enabled': interstitial,
    'every_completed_runs': every,
    'min_interval_seconds': interval,
    'first_after_completed_runs': firstAfter,
  },
  'ad_units_ios': ?units,
};

void main() {
  group('AdsConfig', () {
    test('parses the documented schema', () {
      final c = AdsConfig.parse(
        jsonEncode(
          doc(
            every: 5,
            interval: 120,
            firstAfter: 4,
            units: {
              'rewarded': 'ca-app-pub-1234567890123456/1234567890',
              'interstitial': '',
            },
          ),
        ),
      );
      expect(c.rewardedActive, isTrue);
      expect(c.interstitialActive, isTrue);
      expect(c.interstitialEveryCompletedRuns, 5);
      expect(c.interstitialMinIntervalSeconds, 120);
      expect(c.interstitialFirstAfterCompletedRuns, 4);
      expect(c.rewardedUnitId, 'ca-app-pub-1234567890123456/1234567890');
    });

    test('remote values can only make ads rarer (AD4 bounds)', () {
      for (final bad in [
        doc(every: 2),
        doc(every: 21),
        doc(interval: 59),
        doc(interval: 3601),
        doc(firstAfter: 2),
        doc(every: '3'),
        doc(units: {'rewarded': 'not-a-unit'}),
        {...doc(), 'schema_version': 2},
        {...doc(), 'enabled': 'yes'},
      ]) {
        expect(
          () => AdsConfig.parse(jsonEncode(bad)),
          throwsA(isA<InvalidAdsConfig>()),
          reason: '$bad',
        );
      }
      expect(() => AdsConfig.parse('{'), throwsA(isA<InvalidAdsConfig>()));
      expect(() => AdsConfig.parse('[]'), throwsA(isA<InvalidAdsConfig>()));
    });

    test('master switch turns every placement off', () {
      final c = AdsConfig.parse(jsonEncode(doc(enabled: false)));
      expect(c.rewardedActive, isFalse);
      expect(c.interstitialActive, isFalse);
    });

    test('defaults: on in development, off in production', () {
      expect(AdsConfig.defaultsFor(development: true).enabled, isTrue);
      expect(AdsConfig.defaultsFor(development: false).enabled, isFalse);
      const a = AdsConfig.approved;
      expect(a.interstitialEveryCompletedRuns, 3);
      expect(a.interstitialMinIntervalSeconds, 60);
      expect(a.interstitialFirstAfterCompletedRuns, 3);
    });
  });

  group('AdPolicy', () {
    const live = AdsConfig(
      enabled: true,
      rewardedSecondChance: true,
      interstitialEnabled: true,
      interstitialEveryCompletedRuns: 3,
      interstitialMinIntervalSeconds: 60,
      interstitialFirstAfterCompletedRuns: 3,
      rewardedUnitId: 'ca-app-pub-1234567890123456/1111111111',
      interstitialUnitId: 'ca-app-pub-3940256099942544/4411468910',
    );

    test('production ads are hard-disabled', () {
      expect(productionAdsApproved, isFalse);
      final r = AdPolicy.unitFor(
        AdPlacement.secondChanceRewarded,
        development: false,
        config: live,
      );
      expect(r.unit, isNull);
      expect(r.blocked, AdBlockReason.productionDisabled);
    });

    test('development always uses Google test units, never remote ones', () {
      final r = AdPolicy.unitFor(
        AdPlacement.secondChanceRewarded,
        development: true,
        config: live,
      );
      expect(r.unit, AdTestIds.rewarded);
      expect(
        AdPolicy.unitFor(
          AdPlacement.runEndInterstitial,
          development: true,
          config: live,
        ).unit,
        AdTestIds.interstitial,
      );
    });

    test('production (once approved) refuses test units and empty ids', () {
      expect(
        AdPolicy.unitFor(
          AdPlacement.secondChanceRewarded,
          development: false,
          config: live,
          productionApproved: true,
        ).unit,
        'ca-app-pub-1234567890123456/1111111111',
      );
      expect(
        AdPolicy.unitFor(
          AdPlacement.runEndInterstitial,
          development: false,
          config: live,
          productionApproved: true,
        ).blocked,
        AdBlockReason.noAdUnit,
      );
    });

    test('remote and placement switches', () {
      expect(
        AdPolicy.unitFor(
          AdPlacement.runEndInterstitial,
          development: true,
          config: AdsConfig.off,
        ).blocked,
        AdBlockReason.remoteDisabled,
      );
      final noInterstitial = AdsConfig.parse(
        jsonEncode(doc(interstitial: false)),
      );
      expect(
        AdPolicy.unitFor(
          AdPlacement.runEndInterstitial,
          development: true,
          config: noInterstitial,
        ).blocked,
        AdBlockReason.placementDisabled,
      );
      expect(
        AdPolicy.unitFor(
          AdPlacement.secondChanceRewarded,
          development: true,
          config: noInterstitial,
        ).blocked,
        isNull,
      );
    });
  });

  group('InterstitialPacing', () {
    final t0 = DateTime.utc(2026, 12, 6, 12);
    const config = AdsConfig.approved;

    PacingState runs(int n, [PacingState s = PacingState.initial]) {
      for (var i = 0; i < n; i++) {
        s = InterstitialPacing.recordCompletedRun(s);
      }
      return s;
    }

    test('none before the 3rd completed run, then every 3 runs', () {
      final shownAt = <int>[];
      var s = PacingState.initial;
      for (var run = 1; run <= 9; run++) {
        s = InterstitialPacing.recordCompletedRun(s);
        final now = t0.add(Duration(minutes: run * 2));
        if (InterstitialPacing.check(s, config, now: now) == null) {
          shownAt.add(run);
          s = InterstitialPacing.recordInterstitial(s, now);
        }
      }
      expect(shownAt, [3, 6, 9]);
    });

    test('grace, due, interval, resume and rewarded rules', () {
      expect(
        InterstitialPacing.check(runs(2), config, now: t0),
        AdBlockReason.firstRunsGrace,
      );
      final shown = InterstitialPacing.recordInterstitial(runs(3), t0);
      expect(
        InterstitialPacing.check(runs(2, shown), config, now: t0),
        AdBlockReason.notDueYet,
      );
      expect(
        InterstitialPacing.check(
          runs(3, shown),
          config,
          now: t0.add(const Duration(seconds: 59)),
        ),
        AdBlockReason.tooSoon,
      );
      expect(
        InterstitialPacing.check(
          runs(3, shown),
          config,
          now: t0.add(const Duration(seconds: 60)),
        ),
        isNull,
      );
      final later = t0.add(const Duration(minutes: 5));
      expect(
        InterstitialPacing.check(
          runs(3),
          config,
          now: later,
          resumedAt: later.subtract(const Duration(seconds: 2)),
        ),
        AdBlockReason.justResumed,
      );
      expect(
        InterstitialPacing.check(
          runs(3),
          config,
          now: later,
          rewardedThisRun: true,
        ),
        AdBlockReason.rewardedThisRun,
      );
      // A rewarded ad also counts for the 60 s gap.
      final afterRewarded = InterstitialPacing.recordRewarded(runs(3), later);
      expect(
        InterstitialPacing.check(
          afterRewarded,
          config,
          now: later.add(const Duration(seconds: 30)),
        ),
        AdBlockReason.tooSoon,
      );
    });

    test('state survives restarts; corrupted values reset to zero', () async {
      final prefs = await testPreferences({
        'ads.completedRuns': 'x',
        'ads.runsSinceInterstitial': -4,
      });
      final repo = AdsStateRepository(prefs);
      expect(repo.load().completedRuns, 0);
      expect(repo.load().runsSinceInterstitial, 0);
      await repo.save(
        PacingState(
          completedRuns: 7,
          runsSinceInterstitial: 1,
          lastFullScreenAt: t0,
        ),
      );
      final loaded = AdsStateRepository(prefs).load();
      expect(loaded.completedRuns, 7);
      expect(loaded.runsSinceInterstitial, 1);
      expect(loaded.lastFullScreenAt, t0);
    });
  });
}
