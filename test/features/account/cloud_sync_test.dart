import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:neon_tower/app/router/app_routes.dart';
import 'package:neon_tower/features/account/data/progress_sync_repository.dart';
import 'package:neon_tower/features/account/presentation/account_providers.dart';
import 'package:neon_tower/features/account/presentation/cloud_sync.dart';
import 'package:neon_tower/features/gameplay/domain/run_result.dart';
import 'package:neon_tower/features/infinity/presentation/infinity_providers.dart';
import 'package:neon_tower/features/inventory/presentation/inventory_providers.dart';
import 'package:neon_tower/features/levels/presentation/levels_providers.dart';
import 'package:neon_tower/features/profile/domain/player_stats.dart';
import 'package:neon_tower/features/profile/presentation/profile_providers.dart';
import 'package:neon_tower/features/rewards/domain/daily_reward.dart';
import 'package:neon_tower/features/rewards/presentation/rewards_providers.dart';
import 'package:neon_tower/features/wallet/domain/economy_config.dart';
import 'package:neon_tower/features/wallet/domain/wallet.dart';
import 'package:neon_tower/features/wallet/presentation/wallet_providers.dart';
import 'package:neon_tower/infrastructure/auth/auth_service.dart';
import 'package:neon_tower/infrastructure/backend/backend_api.dart';
import 'package:neon_tower/infrastructure/backend/functions_backend_api.dart';
import 'package:neon_tower/infrastructure/backend/ledger_sync_api.dart';
import 'package:neon_tower/infrastructure/backend/progress_sync_api.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fakes.dart';
import '../../helpers/test_app.dart';

RunResult run(int height, {int combo = 0}) => RunResult(
  height: height,
  score: height,
  perfects: 0,
  maxCombo: combo,
  completed: false,
  duration: const Duration(seconds: 10),
);

void main() {
  late FakeAuthService auth;
  late FakeLedgerServer ledgers;
  late FakeProgressServer server;

  setUp(() {
    auth = FakeAuthService(uid: 'apple-1')
      ..appleLinked = true
      ..nextUid = 'guest-2';
    ledgers = FakeLedgerServer()..uid = 'apple-1';
    server = FakeProgressServer();
  });

  /// An iPhone; a new one unless [prefs] are given.
  Future<ProviderContainer> phone([SharedPreferences? prefs]) async {
    final c = testContainer(
      prefs ?? await testPreferences(),
      extra: [
        authServiceProvider.overrideWithValue(auth),
        ledgerSyncApiProvider.overrideWithValue(ledgers),
        progressSyncApiProvider.overrideWithValue(server),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  Future<bool> sync(ProviderContainer c) => c.read(cloudSyncProvider).sync();
  PlayerStats statsOf(ProviderContainer c) =>
      c.read(playerStatsControllerProvider);
  Future<void> play(ProviderContainer c, int height, {int combo = 0}) => c
      .read(playerStatsControllerProvider.notifier)
      .record(run(height, combo: combo));
  Future<void> own(ProviderContainer c, String skin, String id) => c
      .read(ledgerRepositoryProvider)
      .credit(
        LedgerEntry(
          id: id,
          kind: LedgerKind.reward,
          coinsDelta: 1,
          sourceRef: 'infinity',
          createdAt: testNow,
        ),
        grantItems: [skin],
      );

  test('a new iPhone gets levels, score, stats and streak', () async {
    final a = await phone();
    await a.read(levelProgressControllerProvider.notifier).record('w1-l01', 3);
    await a.read(bestScoreControllerProvider.notifier).record(42);
    await a.read(dailyRewardControllerProvider.notifier).claim();
    await play(a, 20, combo: 6);
    expect(await sync(a), isTrue);

    final b = await phone();
    await play(b, 5, combo: 2);
    expect(await sync(b), isTrue);
    expect(b.read(levelProgressControllerProvider).stars, {'w1-l01': 3});
    expect(b.read(bestScoreControllerProvider), 42);
    expect(b.read(dailyRewardStatusProvider).available, isFalse);
    expect(
      (statsOf(b).runs, statsOf(b).blocks, statsOf(b).bestCombo),
      (2, 25, 6),
    );
    await sync(a);
    expect(statsOf(a), statsOf(b));
  });

  test(
    'stats: syncing again never counts twice, also after a restart',
    () async {
      final prefs = await testPreferences();
      final a = await phone(prefs);
      await play(a, 10);
      final b = await phone();
      await play(b, 1);
      for (var i = 0; i < 3; i++) {
        await sync(a);
        await sync(b);
      }
      expect(statsOf(a).blocks, 11);
      final restarted = await phone(prefs);
      expect(statsOf(restarted).blocks, 11);
      await play(restarted, 100);
      await sync(restarted);
      await sync(b);
      expect((statsOf(restarted).blocks, statsOf(b).blocks), (111, 111));
      expect(server.stats, hasLength(2));
    },
  );

  test('nothing goes down: a run finished during the call is kept', () async {
    final a = await phone();
    server.levels['w1-l01'] = 1;
    server.during = () async {
      await a
          .read(levelProgressControllerProvider.notifier)
          .record('w1-l01', 3);
      await a.read(bestScoreControllerProvider.notifier).record(50);
      await play(a, 7);
    };
    await sync(a);
    expect(a.read(levelProgressControllerProvider).stars, {'w1-l01': 3});
    expect(a.read(bestScoreControllerProvider), 50);
    expect(statsOf(a).blocks, 7);
  });

  test(
    'skin: the account decides, then the last choice of the player',
    () async {
      server.skin = 'skin.ice';
      final a = await phone();
      await own(a, 'skin.ice', 'run:1');
      await own(a, 'skin.gold', 'run:2');
      a.listen(equippedSkinProvider, (_, _) {});
      await a.read(ownedItemsProvider.future);
      await sync(a);
      expect(a.read(equippedSkinProvider), 'skin.ice');
      await a.read(equippedSkinProvider.notifier).equip('skin.gold');
      await sync(a);
      expect(server.received.last.skinChanged, isTrue);
      expect(server.skin, 'skin.gold');
      await sync(a);
      expect(server.received.last.skinChanged, isFalse);
      // Chosen while the server answers: kept, sent next time.
      server.skin = 'skin.ice';
      server.during = () =>
          a.read(equippedSkinProvider.notifier).equip('skin.neon');
      await sync(a);
      expect(a.read(equippedSkinProvider), 'skin.neon');
      server.during = null;
      await sync(a);
      expect(server.skin, 'skin.neon');
    },
  );

  test('offline or another account in the answer: nothing changes', () async {
    final a = await phone();
    server
      ..infinityBest = 99
      ..online = false;
    expect(await sync(a), isFalse);
    server
      ..online = true
      ..uid = 'someone';
    expect(await sync(a), isFalse);
    expect(a.read(bestScoreControllerProvider), 0);
  });

  group('daily reward on two iPhones', () {
    const d = DailyRewardState.new;
    for (final (a, b, expected) in [
      (
        d(lastClaim: '2026-12-20', streak: 5),
        d(lastClaim: '2026-12-26', streak: 1),
        1,
      ),
      (
        d(lastClaim: '2026-12-25', streak: 4),
        d(lastClaim: '2026-12-26', streak: 1),
        5,
      ),
      (
        d(lastClaim: '2026-12-25', streak: 7),
        d(lastClaim: '2026-12-26', streak: 1),
        1,
      ),
      (
        d(lastClaim: '2026-12-26', streak: 1),
        d(lastClaim: '2026-12-26', streak: 5),
        5,
      ),
      (DailyRewardState.initial, d(lastClaim: '2026-12-26', streak: 2), 2),
    ]) {
      test('${a.lastClaim}/${a.streak} + ${b.lastClaim}/${b.streak}', () {
        final merged = d(lastClaim: '2026-12-26', streak: expected);
        expect(a.mergedWith(b), merged);
        expect(b.mergedWith(a), merged);
      });
    }
  });

  group('sign out', () {
    Future<ProviderContainer> player() async {
      final c = await phone();
      await c
          .read(walletServiceProvider)
          .grant(
            id: 'run:mine',
            kind: LedgerKind.reward,
            reward: const Reward(coins: 5),
            sourceRef: 'infinity',
          );
      await c
          .read(levelProgressControllerProvider.notifier)
          .record('w1-l01', 3);
      await play(c, 10);
      return c;
    }

    Future<int> coins(ProviderContainer c) async =>
        (await c.read(ledgerRepositoryProvider).balance()).coins;
    Future<SignOutResult> signOut(ProviderContainer c, {bool force = false}) =>
        c.read(accountControllerProvider.notifier).signOut(force: force);

    test(
      'saves everything, then a new guest; signing in brings it back',
      () async {
        final c = await player();
        expect(await signOut(c), SignOutResult.signedOut);
        expect(ledgers.ids('apple-1'), ['run:mine']);
        expect(server.levels, {'w1-l01': 3});
        expect(await c.read(authUidProvider.future), 'guest-2');
        expect(await coins(c), 0);
        expect(c.read(levelProgressControllerProvider).stars, isEmpty);
        expect(statsOf(c), PlayerStats.zero);

        await play(c, 1);
        auth
          ..uid = 'apple-1'
          ..appleLinked = true;
        expect(await sync(c), isTrue);
        expect(await coins(c), 5);
        expect(c.read(levelProgressControllerProvider).stars, {'w1-l01': 3});
        // A new installation id: the old counters are not overwritten.
        expect((statsOf(c).runs, statsOf(c).blocks), (2, 11));
      },
    );

    test('offline: still signed in, nothing changes', () async {
      final c = await player();
      server.online = false;
      expect(await signOut(c), SignOutResult.offline);
      ledgers.online = false;
      expect(await signOut(c), SignOutResult.offline);
      expect(await signOut(c, force: true), SignOutResult.offline);
      expect(auth.signOuts, 0);
      expect(await coins(c), 5);
      expect(c.read(accountControllerProvider).busy, isFalse);
    });

    test('lines the server holds: asks first', () async {
      final c = await player();
      ledgers.held.add('run:mine');
      expect(await signOut(c), SignOutResult.unsaved);
      expect(auth.signOuts, 0);
      expect(await coins(c), 5);
      expect(await signOut(c, force: true), SignOutResult.signedOut);
      expect(auth.signOuts, 1);
    });

    testWidgets('Account screen', (tester) async {
      tester.view.physicalSize = const Size(1179, 2556);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        testApp(
          await testPreferences(),
          extra: [
            authServiceProvider.overrideWithValue(auth),
            ledgerSyncApiProvider.overrideWithValue(ledgers),
            progressSyncApiProvider.overrideWithValue(server),
          ],
        ),
      );
      await tester.pumpAndSettle();
      GoRouter.of(
        tester.element(find.byType(Navigator).first),
      ).go(AppRoutes.account);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sign out'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(auth.signOuts, 0);
      await tester.tap(find.text('Sign out'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sign out').last);
      await tester.pumpAndSettle();
      expect(find.text('You are signed out.'), findsOneWidget);
      expect(find.text('Guest'), findsOneWidget);
      expect(find.text('Sign out'), findsNothing);
    });
  });

  test('a purchase of the signed-out account waits for it', () {
    VerifyOutcome parse(String reason) => FunctionsBackendApi.parseVerifyResult(
      {'status': 'rejected', 'reason': reason},
    );
    expect(parse('other account'), isA<VerificationUnavailable>());
    expect(parse('invalid signature'), isA<PurchaseRejected>());
  });

  test('this iPhone keeps its id until it is cleared', () async {
    var n = 0;
    final repo = ProgressSyncRepository(
      await testPreferences(),
      () => 'id${n++}',
    );
    expect([await repo.deviceId(), await repo.deviceId()], ['id0', 'id0']);
    await repo.saveSynced('a', 'skin.ice');
    expect((repo.syncedSkin('a'), repo.syncedSkin('b')), ('skin.ice', null));
    await repo.clear();
    expect((await repo.deviceId(), repo.syncedSkin('a')), ('id1', null));
  });

  test('server answers', () async {
    const upload = ProgressUpload(
      device: 'd',
      levels: {'w1-l01': 1},
      infinityBest: 2,
      stats: {'runs': 1},
      equippedSkin: 'skin.neon',
      skinChanged: false,
      daily: (lastClaim: '2026-12-26', streak: 3),
    );
    Future<AccountProgress?> answer(Object? data) => FunctionsProgressSyncApi(
      call: (name, sent) async {
        expect(name, 'syncProgress');
        expect(sent['daily'], {'lastClaim': '2026-12-26', 'streak': 3});
        if (data is Exception) throw data;
        return data;
      },
    ).sync(upload);
    final good = <String, Object?>{
      'uid': 'u',
      'levels': <Object?, Object?>{'w1-l01': 2},
      'infinityBest': 5,
      'otherStats': <Object?, Object?>{'runs': 4},
      'equippedSkin': null,
      'daily': null,
    };
    final result = (await answer(good))!;
    expect(result.levels, {'w1-l01': 2});
    expect(result.otherStats['runs'], 4);
    for (final bad in [
      null,
      'x',
      {...good, 'uid': null},
      {
        ...good,
        'levels': {'w1-l01': '3'},
      },
      {...good, 'daily': <String, Object>{}},
      Exception('offline'),
    ]) {
      expect(await answer(bad), isNull);
    }
  });
}
