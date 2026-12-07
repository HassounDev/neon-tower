import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:neon_tower/app/router/app_routes.dart';
import 'package:neon_tower/features/ads/presentation/ads_diagnostics_screen.dart';
import 'package:neon_tower/features/ads/presentation/ads_providers.dart';
import 'package:neon_tower/features/levels/domain/level_catalog.dart';
import 'package:neon_tower/features/levels/domain/level_definition.dart';
import 'package:neon_tower/features/levels/presentation/levels_providers.dart';
import 'package:neon_tower/features/wallet/presentation/wallet_providers.dart';
import 'package:neon_tower/infrastructure/ads/consent_service.dart';

import '../../helpers/fakes.dart';
import '../../helpers/test_app.dart';

/// Level 1: the first block always misses; after a revive every drop is
/// perfect.
final missThenPerfect = LevelCatalog([
  LevelDefinition(
    id: LevelDefinition.idFor(1, 1),
    world: 1,
    number: 1,
    targetHeight: 2,
    startWidth: 6,
    baseSpeed: 30,
    speedPerBlock: 0,
    maxSpeed: 30,
    perfectTolerance: 0.01,
    twoStarPerfects: 1,
    threeStarPerfects: 2,
  ),
]);

void main() {
  late FakeAdsGateway ads;
  late ProviderContainer container;

  Future<void> frames(WidgetTester tester, int count) async {
    for (var i = 0; i < count; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  Future<void> openApp(
    WidgetTester tester, {
    ConsentState consent = FakeConsentService.granted,
  }) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    ads = FakeAdsGateway();
    await tester.pumpWidget(
      testApp(
        await testPreferences(),
        ads: ads,
        consent: FakeConsentService(result: consent),
        extra: [levelCatalogProvider.overrideWithValue(missThenPerfect)],
      ),
    );
    await tester.pumpAndSettle();
    container = ProviderScope.containerOf(
      tester.element(find.byType(Navigator).first),
    );
    // As main() does after the first frame.
    await container.read(adsControllerProvider.notifier).start();
    await tester.pump();
  }

  Future<void> missFirstBlock(WidgetTester tester) async {
    GoRouter.of(
      tester.element(find.byType(Navigator).first),
    ).go(AppRoutes.level('w1-l01'));
    await frames(tester, 50);
    await tester.tapAt(const Offset(200, 500)); // start
    await frames(tester, 3);
    await tester.tapAt(const Offset(200, 500)); // miss
    await frames(tester, 80);
    expect(find.text('SECOND CHANCE?'), findsOneWidget);
  }

  testWidgets('watch the ad to the end: revive, no Coins or Gems spent', (
    tester,
  ) async {
    await openApp(tester);
    await missFirstBlock(tester);
    expect(find.text('WATCH AN AD TO CONTINUE'), findsOneWidget);
    // The paid options are unchanged (disabled: empty wallet).
    expect(find.text('CONTINUE · 300 COINS'), findsOneWidget);

    await tester.tap(find.text('WATCH AN AD TO CONTINUE'));
    await frames(tester, 5);
    expect(ads.shown, ['rewarded']);
    expect(find.text('SECOND CHANCE?'), findsNothing);

    // The run continues (the panel is gone, the tower is playable).
    expect(find.text('TOWER COLLAPSED'), findsNothing);
    final balance = (await tester.runAsync(
      () => container.read(ledgerRepositoryProvider).balance(),
    ))!;
    expect(balance.coins, 0);
    expect(balance.gems, 0);
  });

  testWidgets('ad closed early: no revive, the panel stays', (tester) async {
    await openApp(tester);
    await missFirstBlock(tester);
    ads.nextShow = FakeShow.closeEarly;
    await tester.tap(find.text('WATCH AN AD TO CONTINUE'));
    await frames(tester, 5);
    expect(find.text('SECOND CHANCE?'), findsOneWidget);
    expect(
      find.text('The ad was not finished: no Second Chance.'),
      findsOneWidget,
    );
    expect(find.text('NO THANKS'), findsOneWidget);
  });

  testWidgets('no fill: the ad option is disabled, the others remain', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    ads = FakeAdsGateway(fill: false);
    await tester.pumpWidget(
      testApp(
        await testPreferences(),
        ads: ads,
        consent: FakeConsentService(result: FakeConsentService.granted),
        extra: [levelCatalogProvider.overrideWithValue(missThenPerfect)],
      ),
    );
    await tester.pumpAndSettle();
    container = ProviderScope.containerOf(
      tester.element(find.byType(Navigator).first),
    );
    await container.read(adsControllerProvider.notifier).start();
    await tester.pump();
    await missFirstBlock(tester);
    expect(find.text('AD UNAVAILABLE'), findsOneWidget);
    await tester.tap(find.text('AD UNAVAILABLE'), warnIfMissed: false);
    await frames(tester, 5);
    expect(ads.shown, isEmpty);
    expect(find.text('NO THANKS'), findsOneWidget);
  });

  testWidgets('no consent: no ad option at all', (tester) async {
    await openApp(tester, consent: FakeConsentService.denied);
    await missFirstBlock(tester);
    expect(find.text('WATCH AN AD TO CONTINUE'), findsNothing);
    expect(find.text('AD UNAVAILABLE'), findsNothing);
    expect(find.text('CONTINUE · 300 COINS'), findsOneWidget);
  });

  testWidgets('settings: ad privacy choices and development diagnostics', (
    tester,
  ) async {
    await openApp(tester);
    GoRouter.of(
      tester.element(find.byType(Navigator).first),
    ).go(AppRoutes.settings);
    await tester.pumpAndSettle();
    expect(find.text('Ad privacy choices'), findsOneWidget);
    await tester.tap(find.text('Ads diagnostics (development)'));
    await tester.pumpAndSettle();
    expect(find.byType(AdsDiagnosticsScreen), findsOneWidget);
    expect(find.text('GADMobileAds'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Open Ad Inspector'),
      300,
      scrollable: find
          .descendant(
            of: find.byType(AdsDiagnosticsScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('Open Ad Inspector'), findsOneWidget);
  });
}
