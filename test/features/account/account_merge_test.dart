import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:neon_tower/app/router/app_routes.dart';
import 'package:neon_tower/features/account/presentation/account_providers.dart';
import 'package:neon_tower/features/account/presentation/cloud_sync.dart';
import 'package:neon_tower/features/infinity/presentation/infinity_providers.dart';
import 'package:neon_tower/features/levels/presentation/levels_providers.dart';
import 'package:neon_tower/features/wallet/domain/economy_config.dart';
import 'package:neon_tower/features/wallet/domain/wallet.dart';
import 'package:neon_tower/features/wallet/presentation/wallet_providers.dart';
import 'package:neon_tower/infrastructure/auth/auth_service.dart';
import 'package:neon_tower/infrastructure/auth/pending_merge.dart';
import 'package:neon_tower/infrastructure/backend/account_deletion_api.dart';
import 'package:neon_tower/infrastructure/backend/account_merge_api.dart';
import 'package:neon_tower/infrastructure/backend/backend_api.dart';
import 'package:neon_tower/infrastructure/backend/ledger_sync_api.dart';
import 'package:neon_tower/infrastructure/backend/progress_sync_api.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fakes.dart';
import '../../helpers/test_app.dart';

void main() {
  const inUse = AppleAccountInUse(null);
  late FakeAuthService auth;
  late FakeAccountMergeApi api;
  late FakeAccountDeletionApi deletion;
  late FakeBackendApi backend;
  late FakeLedgerServer ledgers;
  late SharedPreferences prefs;

  setUp(() async {
    auth = FakeAuthService(uid: 'guest-1', linkResult: inUse);
    api = FakeAccountMergeApi();
    deletion = FakeAccountDeletionApi();
    // Bought earlier with the Apple account, on another iPhone.
    backend = FakeBackendApi()
      ..credited.add(
        const PurchaseGrant(transactionId: 'old', productId: 'p', gems: 100),
      );
    ledgers = FakeLedgerServer()
      ..uid = 'apple-1'
      ..add('apple-1', 'run:old', 'reward', coins: 30);
    prefs = await testPreferences();
  });

  ProviderContainer launch() {
    final c = testContainer(
      prefs,
      extra: [
        authServiceProvider.overrideWithValue(auth),
        accountMergeApiProvider.overrideWithValue(api),
        accountDeletionApiProvider.overrideWithValue(deletion),
        backendApiProvider.overrideWithValue(backend),
        ledgerSyncApiProvider.overrideWithValue(ledgers),
        progressSyncApiProvider.overrideWithValue(FakeProgressServer()),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  /// A guest with a purchase and some progress.
  Future<ProviderContainer> guest() async {
    final c = launch();
    await c
        .read(walletServiceProvider)
        .grant(
          id: 'purchase:mine',
          kind: LedgerKind.purchase,
          reward: const Reward(gems: 50),
          sourceRef: 'test',
        );
    await c.read(levelProgressControllerProvider.notifier).record('w1-l01', 3);
    await c.read(bestScoreControllerProvider.notifier).record(42);
    return c;
  }

  Future<RestoreResult> restore(ProviderContainer c) =>
      c.read(accountControllerProvider.notifier).restoreAppleAccount(inUse);

  Future<void> expectState(
    ProviderContainer c, {
    required String uid,
    required int gems,
    required bool pending,
  }) async {
    expect(auth.uid, uid);
    expect((await c.read(ledgerRepositoryProvider).balance()).gems, gems);
    expect(c.read(levelProgressControllerProvider).stars, {'w1-l01': 3});
    expect(c.read(bestScoreControllerProvider), 42);
    expect(c.read(pendingMergeProvider) != null, pending);
    expect(prefs.containsKey(PendingMergeController.key), pending);
    expect(c.read(accountControllerProvider).busy, isFalse);
  }

  test('restores: old purchases arrive, this iPhone keeps its own', () async {
    final c = await guest();
    expect(await restore(c), RestoreResult.restored);
    expect(api.completed, ['ticket-1']);
    expect(await c.read(authUidProvider.future), 'apple-1');
    await expectState(c, uid: 'apple-1', gems: 150, pending: false);
  });

  test(
    'the wallet of the Apple account arrives once the merge is done',
    () async {
      final c = await guest();
      await c
          .read(walletServiceProvider)
          .grant(
            id: 'run:mine',
            kind: LedgerKind.reward,
            reward: const Reward(coins: 5),
            sourceRef: 'infinity',
          );
      api.outcome = MergeOutcome.unavailable;
      await restore(c);
      expect(await c.read(cloudSyncProvider).sync(), isFalse);
      expect(ledgers.received, isEmpty);
      api.outcome = MergeOutcome.merged;
      await c.read(accountControllerProvider.notifier).resumeMerge();
      expect((await c.read(ledgerRepositoryProvider).balance()).coins, 35);
      expect(ledgers.ids('apple-1'), ['run:old', 'run:mine']);
    },
  );

  test('the ticket is on the iPhone before the account changes', () async {
    final c = await guest();
    String? saved;
    api.onComplete = () =>
        saved = prefs.getStringList(PendingMergeController.key)?.join(' ');
    await restore(c);
    expect(saved, 'guest-1 ticket-1');
  });

  test('no ticket: still the guest, nothing changes', () async {
    final c = await guest();
    api.ticket = null;
    expect(await restore(c), RestoreResult.failed);
    expect(api.completed, isEmpty);
    await expectState(c, uid: 'guest-1', gems: 50, pending: false);
  });

  test('Apple refused or closed: still the guest, nothing changes', () async {
    final c = await guest();
    auth.switchProblem = const LinkCancelled();
    expect(await restore(c), RestoreResult.cancelled);
    auth.switchProblem = const LinkFailed('network');
    expect(await restore(c), RestoreResult.failed);
    expect(api.completed, isEmpty);
    await expectState(c, uid: 'guest-1', gems: 50, pending: false);
  });

  test(
    'connection lost after the switch: finished at the next launch',
    () async {
      final c = await guest();
      api.outcome = MergeOutcome.unavailable;
      expect(await restore(c), RestoreResult.pending);
      await expectState(c, uid: 'apple-1', gems: 50, pending: true);

      // Next launch, still offline, then online.
      final next = launch();
      final controller = next.read(accountControllerProvider.notifier);
      await controller.resumeMerge();
      expect(next.read(pendingMergeProvider)?.guestUid, 'guest-1');
      api.outcome = MergeOutcome.merged;
      await controller.resumeMerge();
      expect(next.read(pendingMergeProvider), isNull);
      expect((await next.read(ledgerRepositoryProvider).balance()).gems, 100);
      await controller.resumeMerge();
      expect(api.completed, ['ticket-1', 'ticket-1', 'ticket-1']);
    },
  );

  test('app closed before the switch: the ticket is dropped', () async {
    await prefs.setStringList(PendingMergeController.key, ['guest-1', 't']);
    final c = launch();
    await c.read(accountControllerProvider.notifier).resumeMerge();
    expect(c.read(pendingMergeProvider), isNull);
    expect(api.completed, isEmpty);
    expect(auth.uid, 'guest-1');
  });

  test('a refused ticket is not retried for ever', () async {
    final c = await guest();
    api.outcome = MergeOutcome.rejected;
    await restore(c);
    expect(c.read(pendingMergeProvider), isNull);
  });

  test('the account is not deleted while its guest waits', () async {
    final c = await guest();
    api.outcome = MergeOutcome.unavailable;
    await restore(c);
    final controller = c.read(accountControllerProvider.notifier);
    expect(await controller.deleteAccount(), DeletionResult.failed);
    expect(deletion.codes, isEmpty);
    api.outcome = MergeOutcome.merged;
    expect(await controller.deleteAccount(), DeletionResult.deleted);
  });

  test('server answers', () async {
    FunctionsAccountMergeApi server(Object? data) => FunctionsAccountMergeApi(
      call: (name, sent) async {
        if (data is Exception) throw data;
        expect(sent, name == 'prepareMerge' ? isEmpty : {'ticket': 't'});
        return data;
      },
    );
    expect(await server({'ticket': 't'}).prepareMerge(), 't');
    for (final bad in [
      null,
      'x',
      {'ticket': ''},
      Exception('offline'),
    ]) {
      expect(await server(bad).prepareMerge(), isNull);
      expect(await server(bad).completeMerge('t'), MergeOutcome.unavailable);
    }
    expect(
      await server({'status': 'merged'}).completeMerge('t'),
      MergeOutcome.merged,
    );
    expect(
      await server({'status': 'rejected', 'reason': 'r'}).completeMerge('t'),
      MergeOutcome.rejected,
    );
  });

  testWidgets('Account screen: cancel, then restore', (tester) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      testApp(
        prefs,
        extra: [
          authServiceProvider.overrideWithValue(auth),
          accountMergeApiProvider.overrideWithValue(api),
        ],
      ),
    );
    await tester.pumpAndSettle();
    GoRouter.of(
      tester.element(find.byType(Navigator).first),
    ).go(AppRoutes.account);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sign in with Apple'));
    await tester.pumpAndSettle();
    expect(find.text('Restore your account?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(auth.uid, 'guest-1');
    expect(api.completed, isEmpty);

    await tester.tap(find.text('Sign in with Apple'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Restore'));
    await tester.pumpAndSettle();
    expect(find.text('Your account has been restored.'), findsOneWidget);
    expect(find.text('Signed in with Apple'), findsOneWidget);
  });
}
