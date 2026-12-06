import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:neon_tower/app/router/app_routes.dart';
import 'package:neon_tower/features/shop/domain/shop_catalog.dart';
import 'package:neon_tower/features/shop/presentation/shop_screen.dart';
import 'package:neon_tower/features/wallet/presentation/wallet_providers.dart';
import 'package:neon_tower/infrastructure/auth/account_identity.dart';
import 'package:neon_tower/infrastructure/backend/backend_api.dart';
import 'package:neon_tower/infrastructure/store/store_gateway.dart';

import '../../helpers/fakes.dart';
import '../../helpers/test_app.dart';

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
  // Not pumpAndSettle: a purchase in flight shows an endless spinner.
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  const catalog = ShopCatalog.bundled;
  final now = DateTime.utc(2026, 12, 6);

  group('catalog', () {
    test('ids use the bundle prefix and are unique', () {
      expect(catalog.productIds, hasLength(catalog.packs.length));
      for (final id in catalog.productIds) {
        expect(id, startsWith('com.allcomp.neontower.'));
      }
    });

    test('promo packs show only inside an active window', () {
      const promo = 'com.allcomp.neontower.promo.weekend';
      bool shows(List<Promotion> promotions) => catalog
          .visible(now: now, promotions: promotions, purchasedProducts: {})
          .any((p) => p.productId == promo);
      expect(shows(const []), isFalse);
      expect(
        shows([
          Promotion(
            productId: promo,
            start: now.subtract(const Duration(days: 1)),
            end: now.add(const Duration(days: 1)),
          ),
        ]),
        isTrue,
      );
      expect(
        shows([
          Promotion(
            productId: promo,
            start: now.add(const Duration(hours: 1)),
            end: now.add(const Duration(days: 2)),
          ),
        ]),
        isFalse,
      );
    });

    test('the starter bundle disappears once bought', () {
      final visible = catalog.visible(
        now: now,
        promotions: const [],
        purchasedProducts: {'com.allcomp.neontower.bundle.starter'},
      );
      expect(
        visible.map((p) => p.productId),
        isNot(contains('com.allcomp.neontower.bundle.starter')),
      );
    });

    test('promotion config is validated', () {
      final ids = catalog.productIds;
      expect(Promotion.parseList('', ids), isEmpty);
      expect(Promotion.parseList('{', ids), isEmpty);
      expect(
        Promotion.parseList(
          '[{"productId":"com.allcomp.neontower.promo.weekend",'
          '"start":"2026-12-05T00:00:00Z","end":"2026-12-08T00:00:00Z"},'
          '{"productId":"unknown","start":"2026-12-05","end":"2026-12-08"},'
          '{"productId":"com.allcomp.neontower.promo.weekend",'
          '"start":"2026-12-09","end":"2026-12-08"}]',
          ids,
        ),
        hasLength(1),
      );
    });
  });

  test('account token is a stable UUID v4', () async {
    final prefs = await testPreferences();
    final token = AccountIdentity(prefs).accountToken;
    expect(
      token,
      matches(
        RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
        ),
      ),
    );
    expect(AccountIdentity(prefs).accountToken, token);
  });

  Future<ProviderContainer> openShop(
    WidgetTester tester, {
    BackendApi? backend,
    FakeStoreGateway? store,
  }) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      testApp(
        await testPreferences(),
        store: store,
        extra: [
          if (backend != null) backendApiProvider.overrideWithValue(backend),
        ],
      ),
    );
    await tester.pumpAndSettle();
    GoRouter.of(
      tester.element(find.byType(Navigator).first),
    ).go(AppRoutes.shop);
    await settle(tester);
    return ProviderScope.containerOf(tester.element(find.byType(ShopScreen)));
  }

  testWidgets('without a backend: packs unavailable, rest of shop works', (
    tester,
  ) async {
    await openShop(
      tester,
      store: FakeStoreGateway(
        prices: {'com.allcomp.neontower.gems.small': '0,99 €'},
      ),
    );
    expect(find.byType(ShopScreen), findsOneWidget);
    expect(find.textContaining('not available yet'), findsOneWidget);
    expect(find.text('0,99 €'), findsNothing);
    expect(find.text('Unavailable'), findsWidgets);
    await tester.scrollUntilVisible(
      find.text('Exchange Gems'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Exchange Gems'), findsOneWidget);
  });

  testWidgets('with a backend: Apple price shown, purchase credited', (
    tester,
  ) async {
    final store = FakeStoreGateway(
      prices: {'com.allcomp.neontower.gems.small': '1,99 €'},
    );
    final backend = FakeBackendApi();
    final container = await openShop(tester, backend: backend, store: store);
    expect(find.textContaining('not available yet'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('1,99 €'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('1,99 €'));
    await settle(tester);
    expect(store.bought.single.$1, 'com.allcomp.neontower.gems.small');

    await tester.runAsync(() async {
      store.emit(
        const StorePurchase(
          productId: 'com.allcomp.neontower.gems.small',
          status: StorePurchaseStatus.purchased,
          transactionId: 'tx-ui',
          signedTransaction: 'jws',
          needsCompletion: true,
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await settle(tester);
    expect(find.text('Purchase credited: +0 Coins, +50 Gems'), findsOneWidget);
    final balance = await tester.runAsync(
      () => container.read(ledgerRepositoryProvider).balance(),
    );
    expect(balance!.gems, 50);
    expect(store.completed, ['tx-ui']);
  });
}
