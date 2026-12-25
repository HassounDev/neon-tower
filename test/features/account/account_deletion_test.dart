import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:neon_tower/app/router/app_routes.dart';
import 'package:neon_tower/features/account/data/link_prompt_repository.dart';
import 'package:neon_tower/features/account/presentation/account_providers.dart';
import 'package:neon_tower/features/infinity/presentation/infinity_providers.dart';
import 'package:neon_tower/features/inventory/presentation/inventory_providers.dart';
import 'package:neon_tower/features/levels/presentation/levels_providers.dart';
import 'package:neon_tower/features/rewards/presentation/rewards_providers.dart';
import 'package:neon_tower/features/settings/data/shared_prefs_settings_repository.dart';
import 'package:neon_tower/features/wallet/domain/economy_config.dart';
import 'package:neon_tower/features/wallet/domain/wallet.dart';
import 'package:neon_tower/features/wallet/presentation/wallet_providers.dart';
import 'package:neon_tower/infrastructure/auth/auth_service.dart';
import 'package:neon_tower/infrastructure/backend/account_deletion_api.dart';
import 'package:neon_tower/infrastructure/database/app_database.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fakes.dart';
import '../../helpers/test_app.dart';

void main() {
  late FakeAuthService auth;
  late FakeAccountDeletionApi api;
  late SharedPreferences prefs;

  setUp(() async {
    auth = FakeAuthService(uid: 'old')..nextUid = 'new';
    api = FakeAccountDeletionApi();
    prefs = await testPreferences({
      SharedPrefsSettingsRepository.kSound: false,
    });
  });

  /// A player with a wallet, progress and a claimed daily reward.
  Future<ProviderContainer> player() async {
    final c = testContainer(
      prefs,
      extra: [
        authServiceProvider.overrideWithValue(auth),
        accountDeletionApiProvider.overrideWithValue(api),
      ],
    );
    addTearDown(c.dispose);
    await c
        .read(walletServiceProvider)
        .grant(
          id: 'purchase:1',
          kind: LedgerKind.purchase,
          reward: const Reward(gems: 50),
          sourceRef: 'test',
        );
    await c.read(levelProgressControllerProvider.notifier).record('w1-l01', 3);
    await c.read(bestScoreControllerProvider.notifier).record(42);
    await c.read(equippedSkinProvider.notifier).equip('skin.sunset');
    await LinkPromptRepository(prefs).recordPrompt(testNow);
    return c;
  }

  Future<DeletionResult> delete(ProviderContainer c) =>
      c.read(accountControllerProvider.notifier).deleteAccount();

  Future<void> expectUntouched(ProviderContainer c) async {
    expect((await c.read(ledgerRepositoryProvider).balance()).gems, 50);
    expect(c.read(levelProgressControllerProvider).stars, {'w1-l01': 3});
    expect(c.read(bestScoreControllerProvider), 42);
    expect(auth.signOuts, 0);
  }

  test('guest: server first, then this iPhone, then a new guest', () async {
    final c = await player();
    expect(await delete(c), DeletionResult.deleted);
    expect(api.codes, [null]);
    expect(auth.signOuts, 1);
    expect(await c.read(authUidProvider.future), 'new');

    final db = c.read(appDatabaseProvider);
    for (final table in db.allTables) {
      expect(await db.select(table).get(), isEmpty);
    }
    expect(c.read(levelProgressControllerProvider).stars, isEmpty);
    expect(c.read(bestScoreControllerProvider), 0);
    expect(c.read(dailyRewardControllerProvider).streak, 0);
    expect(c.read(equippedSkinProvider), 'skin.neon');
    // Also gone from the storage; the device's settings stay.
    expect(prefs.getInt('infinity.best'), 0);
    expect(prefs.getString('levels.stars'), '{}');
    expect(LinkPromptRepository(prefs).lastPromptAt(), isNull);
    expect(prefs.getBool(SharedPrefsSettingsRepository.kSound), isFalse);
    expect(c.read(accountControllerProvider).busy, isFalse);
  });

  test('Apple account: sends the code of a new Apple sign-in', () async {
    auth.appleLinked = true;
    final c = await player();
    api.outcome = AccountDeletionOutcome.deletedAppleAccessRemains;
    expect(await delete(c), DeletionResult.deletedAppleAccessRemains);
    expect(api.codes, ['code-1']);
    expect(auth.signOuts, 1);
  });

  test('Apple sheet closed or refused: nothing is asked or deleted', () async {
    auth.appleLinked = true;
    final c = await player();
    auth.confirmation = const AppleConfirmationCancelled();
    expect(await delete(c), DeletionResult.cancelled);
    auth.confirmation = const AppleConfirmationFailed('network');
    expect(await delete(c), DeletionResult.failed);
    expect(api.codes, isEmpty);
    await expectUntouched(c);
  });

  test('already deleted on the server: this iPhone is cleared', () async {
    auth.appleLinked = true;
    final c = await player();
    auth.confirmation = const AccountAlreadyDeleted();
    expect(await delete(c), DeletionResult.deleted);
    expect((await c.read(ledgerRepositoryProvider).balance()).gems, 0);
  });

  test('server unavailable: nothing changes on this iPhone', () async {
    final c = await player();
    api.outcome = AccountDeletionOutcome.failed;
    expect(await delete(c), DeletionResult.failed);
    await expectUntouched(c);
  });

  test('server answers', () async {
    Future<AccountDeletionOutcome> answer(Object? data) =>
        FunctionsAccountDeletionApi(
          call: (name, sent) async {
            expect(name, 'deleteAccount');
            expect(sent, {'authorizationCode': 'c'});
            return data;
          },
        ).deleteAccount(appleAuthorizationCode: 'c');
    expect(
      await answer({'status': 'deleted', 'appleAccess': 'revoked'}),
      AccountDeletionOutcome.deleted,
    );
    expect(
      await answer({'status': 'deleted', 'appleAccess': 'not-revoked'}),
      AccountDeletionOutcome.deletedAppleAccessRemains,
    );
    for (final bad in [
      null,
      'x',
      {'status': 'apple-sign-in-required'},
    ]) {
      expect(await answer(bad), AccountDeletionOutcome.failed);
    }
    expect(
      await FunctionsAccountDeletionApi(
        call: (_, sent) async {
          expect(sent, isEmpty);
          throw Exception('offline');
        },
      ).deleteAccount(),
      AccountDeletionOutcome.failed,
    );
  });

  testWidgets('Account screen: confirm, delete, message', (tester) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      testApp(
        prefs,
        extra: [
          authServiceProvider.overrideWithValue(auth),
          accountDeletionApiProvider.overrideWithValue(api),
        ],
      ),
    );
    await tester.pumpAndSettle();
    GoRouter.of(
      tester.element(find.byType(Navigator).first),
    ).go(AppRoutes.account);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Delete account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(api.codes, isEmpty);

    await tester.tap(find.text('Delete account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(api.codes, [null]);
    expect(find.text('Your account has been deleted.'), findsOneWidget);
    expect(find.text('Guest'), findsOneWidget);
  });
}
