import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:neon_tower/app/router/app_routes.dart';
import 'package:neon_tower/features/account/data/link_prompt_repository.dart';
import 'package:neon_tower/features/account/domain/link_prompt_policy.dart';
import 'package:neon_tower/features/account/presentation/account_providers.dart';
import 'package:neon_tower/features/account/presentation/account_screen.dart';
import 'package:neon_tower/features/levels/presentation/levels_providers.dart';
import 'package:neon_tower/features/wallet/domain/economy_config.dart';
import 'package:neon_tower/features/wallet/domain/wallet.dart';
import 'package:neon_tower/features/wallet/presentation/wallet_providers.dart';
import 'package:neon_tower/infrastructure/auth/auth_service.dart';

import '../../helpers/fakes.dart';
import '../../helpers/test_app.dart';

void main() {
  group('LinkPromptPolicy', () {
    final now = testNow;
    LinkPromptReason? reason({
      bool hasAccount = true,
      bool isGuest = true,
      bool hasPurchase = false,
      int levels = 0,
      DateTime? last,
    }) => LinkPromptPolicy.reasonToPrompt(
      hasAccount: hasAccount,
      isGuest: isGuest,
      hasPurchase: hasPurchase,
      completedLevels: levels,
      now: now,
      lastPromptAt: last,
    );

    test('first purchase, then 10 levels', () {
      expect(reason(), isNull);
      expect(reason(levels: 9), isNull);
      expect(reason(levels: 10), LinkPromptReason.levelsCompleted);
      expect(reason(hasPurchase: true), LinkPromptReason.firstPurchase);
    });

    test('never for linked accounts or without an account', () {
      expect(reason(isGuest: false, hasPurchase: true), isNull);
      expect(reason(hasAccount: false, hasPurchase: true), isNull);
    });

    test('at most once a week', () {
      expect(
        reason(hasPurchase: true, last: now.subtract(const Duration(days: 6))),
        isNull,
      );
      expect(
        reason(hasPurchase: true, last: now.subtract(const Duration(days: 7))),
        LinkPromptReason.firstPurchase,
      );
    });

    test('last prompt date persists', () async {
      final prefs = await testPreferences();
      final repo = LinkPromptRepository(prefs);
      expect(repo.lastPromptAt(), isNull);
      await repo.recordPrompt(now);
      expect(LinkPromptRepository(prefs).lastPromptAt(), now);
    });
  });

  group('AccountController', () {
    test('links the guest account (same uid)', () async {
      final auth = FakeAuthService(uid: 'guest-1');
      final c = testContainer(
        await testPreferences(),
        extra: [authServiceProvider.overrideWithValue(auth)],
      );
      addTearDown(c.dispose);
      final result = await c
          .read(accountControllerProvider.notifier)
          .linkWithApple();
      expect(result, isA<Linked>());
      expect((result as Linked).account.uid, 'guest-1');
      expect(auth.appleLinked, isTrue);
    });

    test(
      'Apple ID already used elsewhere is reported, nothing changes',
      () async {
        final auth = FakeAuthService(
          uid: 'guest-1',
          linkResult: const AppleAccountInUse(null),
        );
        final c = testContainer(
          await testPreferences(),
          extra: [authServiceProvider.overrideWithValue(auth)],
        );
        addTearDown(c.dispose);
        final result = await c
            .read(accountControllerProvider.notifier)
            .linkWithApple();
        expect(result, isA<AppleAccountInUse>());
        expect(auth.appleLinked, isFalse);
      },
    );
  });

  group('screens', () {
    Future<ProviderContainer> open(
      WidgetTester tester,
      FakeAuthService auth, {
      String route = AppRoutes.account,
    }) async {
      tester.view.physicalSize = const Size(1179, 2556);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        testApp(
          await testPreferences(),
          extra: [authServiceProvider.overrideWithValue(auth)],
        ),
      );
      await tester.pumpAndSettle();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(Navigator).first),
      );
      GoRouter.of(tester.element(find.byType(Navigator).first)).go(route);
      await tester.pumpAndSettle();
      return container;
    }

    testWidgets('guest → Sign in with Apple → signed in', (tester) async {
      final auth = FakeAuthService(uid: 'guest-1');
      await open(tester, auth);
      expect(find.byType(AccountScreen), findsOneWidget);
      expect(find.text('Guest'), findsOneWidget);
      await tester.tap(find.text('Sign in with Apple'));
      await tester.pumpAndSettle();
      expect(auth.linkCalls, 1);
      expect(find.text('Signed in with Apple'), findsWidgets);
      expect(find.text('relay@privaterelay.appleid.com'), findsOneWidget);
      expect(find.text('Sign in with Apple'), findsNothing);
    });

    testWidgets('no account (offline / no Firebase): explained, no button', (
      tester,
    ) async {
      await open(tester, FakeAuthService());
      expect(
        find.text('Accounts are unavailable right now. Check your connection.'),
        findsOneWidget,
      );
      expect(find.text('Sign in with Apple'), findsNothing);
    });

    testWidgets('Settings has an Account entry', (tester) async {
      await open(tester, FakeAuthService(uid: 'g'), route: AppRoutes.settings);
      await tester.tap(find.text('Account'));
      await tester.pumpAndSettle();
      expect(find.byType(AccountScreen), findsOneWidget);
    });

    testWidgets('Home suggests signing in after 10 levels, once', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1179, 2556);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final prefs = await testPreferences({
        'levels.progress':
            '{"stars":{${[for (var i = 1; i <= 10; i++) '"w1-l${i.toString().padLeft(2, '0')}":1'].join(',')}}}',
      });
      final auth = FakeAuthService(uid: 'guest-1');
      await tester.pumpWidget(
        testApp(prefs, extra: [authServiceProvider.overrideWithValue(auth)]),
      );
      await tester.pumpAndSettle();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(Navigator).first),
      );
      if (container.read(levelProgressControllerProvider).stars.length < 10) {
        // Storage format differs: seed through the controller instead.
        for (var i = 1; i <= 10; i++) {
          await container
              .read(levelProgressControllerProvider.notifier)
              .record('w1-l${i.toString().padLeft(2, '0')}', 1);
        }
        await tester.pumpAndSettle();
      }
      expect(find.text('Save your progress'), findsOneWidget);
      await tester.tap(find.text('Not now'));
      await tester.pumpAndSettle();
      expect(find.text('Save your progress'), findsNothing);
      expect(LinkPromptRepository(prefs).lastPromptAt(), isNotNull);
      expect(container.read(linkPromptReasonProvider), isNull);
    });

    testWidgets('Home suggests signing in after the first purchase', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1179, 2556);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final auth = FakeAuthService(uid: 'guest-1');
      await tester.pumpWidget(
        testApp(
          await testPreferences(),
          extra: [authServiceProvider.overrideWithValue(auth)],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Save your progress'), findsNothing);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(Navigator).first),
      );
      await tester.runAsync(
        () => container
            .read(walletServiceProvider)
            .grant(
              id: 'purchase:1',
              kind: LedgerKind.purchase,
              reward: const Reward(gems: 50),
              sourceRef: 'test',
            ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Thanks for your purchase'), findsOneWidget);
    });
  });
}
