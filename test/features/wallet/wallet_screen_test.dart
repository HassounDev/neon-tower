import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:neon_tower/app/router/app_routes.dart';
import 'package:neon_tower/features/wallet/domain/economy_config.dart';
import 'package:neon_tower/features/wallet/domain/wallet.dart';
import 'package:neon_tower/features/wallet/presentation/wallet_providers.dart';
import 'package:neon_tower/features/wallet/presentation/wallet_screen.dart';

import '../../helpers/test_app.dart';

/// Drift runs real async work: let it finish, then rebuild.
Future<void> settleDatabase(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

void main() {
  Future<ProviderContainer> openApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(testApp(await testPreferences()));
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(
      tester.element(find.byType(Navigator).first),
    );
  }

  testWidgets('home shows balances; wallet exchanges Gems for Coins', (
    tester,
  ) async {
    final container = await openApp(tester);
    await tester.runAsync(
      () => container
          .read(walletServiceProvider)
          .grant(
            id: 'seed',
            kind: LedgerKind.adjustment,
            reward: const Reward(coins: 1500, gems: 25),
            sourceRef: 'test',
          ),
    );
    await settleDatabase(tester);
    expect(find.text('1,500'), findsOneWidget);
    expect(find.text('25'), findsOneWidget);

    await tester.tap(find.text('1,500'));
    await tester.pumpAndSettle();
    expect(find.byType(WalletScreen), findsOneWidget);
    expect(find.text('10 Gems = 1,000 Coins'), findsOneWidget);

    await tester.tap(find.byTooltip('More Gems'));
    await tester.pump();
    await tester.tap(find.text('EXCHANGE'));
    await settleDatabase(tester);
    expect(find.text('20 Gems exchanged for 2,000 Coins'), findsOneWidget);
    expect(find.text('3,500'), findsWidgets);
    expect(find.text('5'), findsWidgets);
    expect(find.text('Exchange'), findsWidgets, reason: 'history line');
  });

  testWidgets('exchange is disabled below one step of Gems', (tester) async {
    final container = await openApp(tester);
    GoRouter.of(
      tester.element(find.byType(Navigator).first),
    ).go(AppRoutes.wallet);
    await tester.pumpAndSettle();
    expect(container.read(economyConfigProvider), isA<EconomyConfig>());
    expect(
      find.text('No transactions yet. Play to earn Coins!'),
      findsOneWidget,
    );
    await tester.tap(find.text('EXCHANGE'));
    await tester.pumpAndSettle();
    expect(find.textContaining('exchanged'), findsNothing);
  });
}
