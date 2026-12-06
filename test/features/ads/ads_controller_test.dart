import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:neon_tower/core/environment/app_environment.dart';
import 'package:neon_tower/features/ads/domain/ad_policy.dart';
import 'package:neon_tower/features/ads/presentation/ads_providers.dart';
import 'package:neon_tower/infrastructure/ads/consent_service.dart';
import 'package:neon_tower/infrastructure/remote_config/remote_config_service.dart';

import '../../helpers/fakes.dart';
import '../../helpers/test_app.dart';

void main() {
  late FakeAdsGateway ads;
  late FakeConsentService consent;
  late DateTime now;
  late ProviderContainer c;
  late NoopRemoteConfigService remote;

  Future<void> setUpContainer({
    ConsentState consentResult = FakeConsentService.granted,
    bool production = false,
    Map<String, String> remoteValues = const {},
  }) async {
    ads = FakeAdsGateway();
    consent = FakeConsentService(result: consentResult);
    now = testNow;
    remote = NoopRemoteConfigService();
    await remote.setDefaults(remoteValues);
    c = testContainer(
      await testPreferences(),
      clock: () => now,
      ads: ads,
      consent: consent,
      environment: production
          ? AppEnvironment.production
          : AppEnvironment.development,
      extra: [remoteConfigServiceProvider.overrideWithValue(remote)],
    );
    addTearDown(c.dispose);
    c.listen(adsControllerProvider, (_, _) {});
  }

  AdsController controller() => c.read(adsControllerProvider.notifier);
  AdsStatus status() => c.read(adsControllerProvider);

  Future<void> start() async {
    await controller().start();
    await pumpEventQueue();
  }

  group('consent and start-up', () {
    test(
      'consent granted: SDK initialized, both test units preloaded',
      () async {
        await setUpContainer();
        await start();
        expect(consent.gathers, 1);
        expect(ads.initializations, 1);
        expect(ads.rewardedLoads, [AdTestIds.rewarded]);
        expect(ads.interstitialLoads, [AdTestIds.interstitial]);
        expect(status().rewarded.state, AdSlotState.ready);
        expect(status().interstitial.state, AdSlotState.ready);
        expect(status().sdk!.adapters.single.ready, isTrue);
        await controller().start(); // idempotent
        expect(consent.gathers, 1);
      },
    );

    test('no consent: no SDK start and no ad request at all', () async {
      await setUpContainer(consentResult: FakeConsentService.denied);
      await start();
      expect(ads.initializations, 0);
      expect(ads.rewardedLoads, isEmpty);
      expect(ads.interstitialLoads, isEmpty);
      expect(status().rewarded.blocked, AdBlockReason.consentNotGiven);
      expect(controller().rewardedOffered, isFalse);
    });

    test('UMP error: never assumes consent', () async {
      await setUpContainer(
        consentResult: const ConsentState(
          status: ConsentStatus.error,
          error: 'offline',
        ),
      );
      await start();
      expect(ads.initializations, 0);
      expect(status().consent.error, 'offline');
    });

    test('production: no UMP, no SDK, nothing requested', () async {
      await setUpContainer(production: true);
      await start();
      expect(consent.gathers, 0);
      expect(ads.initializations, 0);
      expect(status().rewarded.blocked, AdBlockReason.productionDisabled);
    });

    test('remote master switch off: nothing requested', () async {
      await setUpContainer(
        remoteValues: {
          'ads_config': jsonEncode({
            'schema_version': 1,
            'enabled': false,
            'rewarded_second_chance': true,
            'interstitial': {
              'enabled': true,
              'every_completed_runs': 3,
              'min_interval_seconds': 60,
              'first_after_completed_runs': 3,
            },
          }),
        },
      );
      await start();
      expect(consent.gathers, 0);
      expect(ads.rewardedLoads, isEmpty);
      expect(status().interstitial.blocked, AdBlockReason.remoteDisabled);
    });

    test('withdrawing consent discards loaded ads at once', () async {
      await setUpContainer();
      await start();
      consent.afterPrivacyOptions = FakeConsentService.denied;
      await controller().showPrivacyOptions();
      await pumpEventQueue();
      expect(ads.disposed, containsAll(['rewarded', 'interstitial']));
      expect(status().rewarded.state, AdSlotState.blocked);
      expect(controller().rewardedOffered, isFalse);
    });

    test('debug settings are passed only in development', () async {
      await setUpContainer();
      await start();
      expect(consent.lastDebug, isNotNull);
    });
  });

  group('rewarded Second Chance', () {
    test('earned once per run; duplicate callbacks ignored', () async {
      await setUpContainer();
      await start();
      final run = Object();
      ads.nextShow = FakeShow.duplicateReward;
      expect(
        await controller().showRewardedSecondChance(run),
        RewardedOutcome.earned,
      );
      await pumpEventQueue();
      expect(ads.shown, ['rewarded']);
      // The next ad was preloaded, but this run cannot be rewarded again.
      expect(status().rewarded.state, AdSlotState.ready);
      expect(
        await controller().showRewardedSecondChance(run),
        RewardedOutcome.alreadyUsed,
      );
      expect(ads.shown, ['rewarded']);
      // Another run can.
      expect(
        await controller().showRewardedSecondChance(Object()),
        RewardedOutcome.earned,
      );
    });

    test('closed early: no reward, the run may try again', () async {
      await setUpContainer();
      await start();
      final run = Object();
      ads.nextShow = FakeShow.closeEarly;
      expect(
        await controller().showRewardedSecondChance(run),
        RewardedOutcome.notEarned,
      );
      await pumpEventQueue();
      ads.nextShow = FakeShow.complete;
      expect(
        await controller().showRewardedSecondChance(run),
        RewardedOutcome.earned,
      );
    });

    test('failed to show / not loaded: unavailable, no reward', () async {
      await setUpContainer();
      await start();
      ads.nextShow = FakeShow.failToShow;
      expect(
        await controller().showRewardedSecondChance(Object()),
        RewardedOutcome.unavailable,
      );
      await pumpEventQueue();
      ads.fill = false;
      ads.nextShow = FakeShow.complete;
      // The ad preloaded after the failure is used; the next one cannot load.
      expect(
        await controller().showRewardedSecondChance(Object()),
        RewardedOutcome.earned,
      );
      await pumpEventQueue();
      expect(status().rewarded.state, AdSlotState.failed);
      expect(status().rewarded.lastError, '3 no fill');
      expect(
        await controller().showRewardedSecondChance(Object()),
        RewardedOutcome.unavailable,
      );
    });

    test('an ad older than one hour is discarded, not shown', () async {
      await setUpContainer();
      await start();
      now = now.add(const Duration(hours: 1));
      expect(
        await controller().showRewardedSecondChance(Object()),
        RewardedOutcome.unavailable,
      );
      expect(ads.disposed, contains('rewarded'));
      expect(ads.shown, isEmpty);
    });

    test('a late answer after a discard is disposed, not used', () async {
      await setUpContainer();
      ads.holdLoads = true;
      await start();
      expect(status().rewarded.state, AdSlotState.loading);
      consent.afterPrivacyOptions = FakeConsentService.denied;
      await controller().showPrivacyOptions();
      for (final p in ads.pending) {
        p.complete();
      }
      await pumpEventQueue();
      expect(ads.disposed, containsAll(['rewarded', 'interstitial']));
      expect(status().rewarded.state, AdSlotState.blocked);
    });
  });

  group('interstitial', () {
    Future<List<int>> playRuns(int count) async {
      final shownAt = <int>[];
      for (var run = 1; run <= count; run++) {
        now = now.add(const Duration(minutes: 2));
        controller().recordCompletedRun();
        final before = ads.shown.length;
        await controller().maybeShowInterstitial();
        await pumpEventQueue();
        if (ads.shown.length > before) shownAt.add(run);
      }
      return shownAt;
    }

    test('after runs 3, 6, 9 when leaving results', () async {
      await setUpContainer();
      await start();
      expect(await playRuns(9), [3, 6, 9]);
      expect(status().pacing.completedRuns, 9);
    });

    test(
      'never right after a rewarded Second Chance in the same run',
      () async {
        await setUpContainer();
        await start();
        await playRuns(2);
        now = now.add(const Duration(minutes: 2));
        await controller().showRewardedSecondChance(Object());
        now = now.add(const Duration(minutes: 2));
        controller().recordCompletedRun();
        await controller().maybeShowInterstitial();
        expect(ads.shown, ['rewarded']);
        expect(
          status().lastInterstitialDecision,
          AdBlockReason.rewardedThisRun,
        );
        // Due again at the next natural break.
        now = now.add(const Duration(minutes: 2));
        controller().recordCompletedRun();
        await controller().maybeShowInterstitial();
        expect(ads.shown, ['rewarded', 'interstitial']);
      },
    );

    test('not right after a return from the background', () async {
      await setUpContainer();
      await start();
      await playRuns(2);
      now = now.add(const Duration(minutes: 2));
      controller()
        ..recordCompletedRun()
        ..notifyResumed();
      now = now.add(const Duration(seconds: 2));
      await controller().maybeShowInterstitial();
      expect(status().lastInterstitialDecision, AdBlockReason.justResumed);
      expect(ads.shown, isEmpty);
    });

    test('no ad ready: nothing happens, the counter waits', () async {
      await setUpContainer();
      ads.fill = false;
      await start();
      await playRuns(3);
      expect(ads.shown, isEmpty);
      expect(status().lastInterstitialDecision, AdBlockReason.notLoaded);
      expect(status().pacing.runsSinceInterstitial, 3);
    });

    test('frequency follows Remote Config within bounds', () async {
      await setUpContainer(
        remoteValues: {
          'ads_config': jsonEncode({
            'schema_version': 1,
            'enabled': true,
            'rewarded_second_chance': true,
            'interstitial': {
              'enabled': true,
              'every_completed_runs': 5,
              'min_interval_seconds': 60,
              'first_after_completed_runs': 3,
            },
          }),
        },
      );
      await start();
      expect(await playRuns(10), [5, 10]);
    });
  });
}
