import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:neon_tower/app/router/app_routes.dart';
import 'package:neon_tower/features/inventory/data/shared_prefs_equipped_skin_repository.dart';
import 'package:neon_tower/features/inventory/domain/skins.dart';
import 'package:neon_tower/features/inventory/presentation/inventory_providers.dart';
import 'package:neon_tower/features/inventory/presentation/locker_screen.dart';
import 'package:neon_tower/features/wallet/domain/economy_config.dart';
import 'package:neon_tower/features/wallet/domain/wallet.dart';
import 'package:neon_tower/features/wallet/presentation/wallet_providers.dart';

import '../../helpers/test_app.dart';

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

void main() {
  group('skin catalog', () {
    test('prices follow the approved ranges; ids are unique', () {
      expect(Skins.all.map((s) => s.id).toSet(), hasLength(Skins.all.length));
      for (final skin in Skins.all.where((s) => !s.isFree)) {
        final price = skin.price!;
        if (skin.premium) {
          expect(price.currency, Currency.gems);
          expect(price.amount, inInclusiveRange(60, 150));
        } else {
          expect(price.currency, Currency.coins);
          expect(price.amount, inInclusiveRange(2000, 8000));
        }
        expect(skinPalettes[skin.id], isNotEmpty, reason: skin.id);
      }
      expect(Skins.isOwned(Skins.neon, const {}), isTrue);
    });

    test('unknown saved skins fall back to the default', () async {
      expect(
        SharedPrefsEquippedSkinRepository(
          await testPreferences({SharedPrefsEquippedSkinRepository.key: 'x'}),
        ).load(),
        Skins.neon.id,
      );
    });

    test('the default skin keeps each mode\'s own colours', () {
      const fallback = [Colors.red];
      expect(paletteFor(Skins.neon.id, fallback), fallback);
      expect(paletteFor('skin.gold', fallback), skinPalettes['skin.gold']);
    });
  });

  testWidgets('Locker: buy with Coins, auto-equip, equip another', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final prefs = await testPreferences();
    await tester.pumpWidget(testApp(prefs));
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(Navigator).first),
    );
    await tester.runAsync(
      () => container
          .read(walletServiceProvider)
          .grant(
            id: 'seed',
            kind: LedgerKind.adjustment,
            reward: const Reward(coins: 2500),
            sourceRef: 'test',
          ),
    );
    GoRouter.of(
      tester.element(find.byType(Navigator).first),
    ).go(AppRoutes.inventory);
    await settle(tester);
    expect(find.byType(LockerScreen), findsOneWidget);
    expect(find.text('Equipped'), findsOneWidget, reason: 'Neon by default');

    await tester.tap(find.text('2,000'));
    await tester.pumpAndSettle();
    expect(find.text('Buy for 2,000 Coins?'), findsOneWidget);
    await tester.tap(find.text('Buy'));
    await settle(tester);
    expect(find.text('Sunset unlocked and equipped'), findsOneWidget);
    expect(container.read(equippedSkinProvider), 'skin.sunset');
    expect(
      (await tester.runAsync(
        () => container.read(ledgerRepositoryProvider).balance(),
      ))!.coins,
      500,
    );

    // Too expensive now: the Ice button (3,000) is disabled.
    await tester.tap(find.text('3,000'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text('Buy for 3,000 Coins?'), findsNothing);

    await tester.tap(find.text('Equip'));
    await settle(tester);
    expect(container.read(equippedSkinProvider), Skins.neon.id);
    expect(SharedPrefsEquippedSkinRepository(prefs).load(), Skins.neon.id);
  });
}
