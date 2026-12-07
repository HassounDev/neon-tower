import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:neon_tower/app/router/app_routes.dart';
import 'package:neon_tower/core/l10n/l10n.dart';
import 'package:neon_tower/features/ads/presentation/ads_providers.dart';
import 'package:neon_tower/features/gameplay/domain/stack_simulation.dart';
import 'package:neon_tower/features/gameplay/presentation/second_chance_panel.dart';
import 'package:neon_tower/features/gameplay/presentation/stack_painter.dart';
import 'package:neon_tower/features/levels/domain/level_catalog.dart';
import 'package:neon_tower/features/levels/domain/level_definition.dart';
import 'package:neon_tower/features/levels/presentation/levels_providers.dart';
import 'package:neon_tower/features/wallet/domain/economy_config.dart';
import 'package:neon_tower/features/wallet/domain/wallet.dart';
import 'package:neon_tower/features/wallet/presentation/wallet_providers.dart';
import 'package:neon_tower/shared/theme/app_theme.dart';
import 'package:neon_tower/shared/widgets/neon_button.dart';

import '../../../helpers/fakes.dart';
import '../../../helpers/test_app.dart';

/// Level 1: a 6-wide tower whose first block always misses.
final missFirst = LevelCatalog([
  LevelDefinition(
    id: LevelDefinition.idFor(1, 1),
    world: 1,
    number: 1,
    targetHeight: 5,
    startWidth: 6,
    baseSpeed: 30,
    speedPerBlock: 0,
    maxSpeed: 30,
    perfectTolerance: 0.01,
    twoStarPerfects: 1,
    threeStarPerfects: 2,
  ),
]);

enum Method { coins, gems, ad }

void main() {
  Future<void> frames(WidgetTester tester, int count) async {
    for (var i = 0; i < count; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  StackSimulation simulation(WidgetTester tester) {
    final paint = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .firstWhere((p) => p.painter is StackPainter);
    return (paint.painter! as StackPainter).controller.simulation;
  }

  group('all three Second Chance methods widen the same way', () {
    Future<StackSimulation> reviveWith(
      WidgetTester tester,
      Method method,
    ) async {
      tester.view.physicalSize = const Size(1179, 2556);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final ads = FakeAdsGateway();
      await tester.pumpWidget(
        testApp(
          await testPreferences(),
          ads: ads,
          consent: FakeConsentService(result: FakeConsentService.granted),
          extra: [levelCatalogProvider.overrideWithValue(missFirst)],
        ),
      );
      await tester.pumpAndSettle();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(Navigator).first),
      );
      if (method == Method.ad) {
        await container.read(adsControllerProvider.notifier).start();
      } else {
        await tester.runAsync(
          () => container
              .read(walletServiceProvider)
              .grant(
                id: 'seed',
                kind: LedgerKind.adjustment,
                reward: method == Method.coins
                    ? const Reward(coins: 300)
                    : const Reward(gems: 3),
                sourceRef: 'test',
              ),
        );
      }
      GoRouter.of(
        tester.element(find.byType(Navigator).first),
      ).go(AppRoutes.level('w1-l01'));
      await frames(tester, 50);
      await tester.tapAt(const Offset(200, 500)); // start
      await frames(tester, 3);
      await tester.tapAt(const Offset(200, 500)); // miss
      await frames(tester, 80);
      expect(find.text('SECOND CHANCE?'), findsOneWidget);
      final before = simulation(tester).top.width;
      expect(before, 6);

      final label = switch (method) {
        Method.coins => 'CONTINUE · 300 COINS',
        Method.gems => 'CONTINUE · 3 GEMS',
        Method.ad => 'WATCH AN AD TO CONTINUE',
      };
      await tester.tap(find.text(label));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await frames(tester, 5);
      expect(find.text('SECOND CHANCE?'), findsNothing);
      if (method == Method.ad) expect(ads.shown, ['rewarded']);
      return simulation(tester);
    }

    for (final method in Method.values) {
      testWidgets('${method.name}: platform and next block x5', (tester) async {
        final sim = await reviveWith(tester, method);
        expect(sim.revived, isTrue);
        expect(sim.revives, 1, reason: 'counted once');
        expect(sim.top.width, 30);
        expect(sim.top.center, 0);
        expect(sim.moving!.width, 30);
        expect(sim.result.revived, isTrue, reason: 'fairness caps apply');
        expect(sim.result.revivesLeft, 2);
      });
    }
  });

  group('three Second Chances per run', () {
    /// 1-wide tower: 1 → 5 → 25 → 90, so a miss stays possible after the
    /// first two Second Chances.
    final narrow = LevelCatalog([
      LevelDefinition(
        id: LevelDefinition.idFor(1, 1),
        world: 1,
        number: 1,
        targetHeight: 30,
        startWidth: 1,
        baseSpeed: 30,
        speedPerBlock: 0,
        maxSpeed: 30,
        perfectTolerance: 0.01,
        twoStarPerfects: 1,
        threeStarPerfects: 2,
      ),
    ]);

    late FakeAdsGateway ads;
    late ProviderContainer container;

    Future<void> open(
      WidgetTester tester, {
      int coins = 0,
      int gems = 0,
      bool fill = true,
    }) async {
      tester.view.physicalSize = const Size(1179, 2556);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      ads = FakeAdsGateway(fill: fill);
      await tester.pumpWidget(
        testApp(
          await testPreferences(),
          ads: ads,
          consent: FakeConsentService(result: FakeConsentService.granted),
          extra: [levelCatalogProvider.overrideWithValue(narrow)],
        ),
      );
      await tester.pumpAndSettle();
      container = ProviderScope.containerOf(
        tester.element(find.byType(Navigator).first),
      );
      await container.read(adsControllerProvider.notifier).start();
      if (coins + gems > 0) {
        await tester.runAsync(
          () => container
              .read(walletServiceProvider)
              .grant(
                id: 'seed',
                kind: LedgerKind.adjustment,
                reward: Reward(coins: coins, gems: gems),
                sourceRef: 'test',
              ),
        );
      }
      GoRouter.of(
        tester.element(find.byType(Navigator).first),
      ).go(AppRoutes.level('w1-l01'));
      await frames(tester, 50);
      await tester.tapAt(const Offset(200, 500)); // start
      await frames(tester, 2);
    }

    /// Waits until the moving block is clear of the tower, drops it (a
    /// miss), and waits for the Second Chance panel or the result.
    Future<void> miss(WidgetTester tester) async {
      for (var i = 0; i < 2000; i++) {
        final sim = simulation(tester);
        final m = sim.moving;
        if (m != null && (m.right < sim.top.left || m.left > sim.top.right)) {
          await tester.tapAt(const Offset(200, 500));
          await frames(tester, 80);
          return;
        }
        await tester.pump(const Duration(milliseconds: 16));
      }
      fail('no miss possible');
    }

    Future<void> tapAndSettle(WidgetTester tester, String label) async {
      await tester.tap(find.text(label));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await frames(tester, 5);
    }

    Future<int> balance(WidgetTester tester, {required bool gems}) async {
      final b = (await tester.runAsync(
        () => container.read(ledgerRepositoryProvider).balance(),
      ))!;
      return gems ? b.gems : b.coins;
    }

    bool enabled(WidgetTester tester, String label) =>
        tester
            .widget<NeonButton>(
              find.ancestor(
                of: find.text(label),
                matching: find.byType(NeonButton),
              ),
            )
            .onPressed !=
        null;

    testWidgets('mixed payments: 300 Coins, then 6 Gems, then an ad', (
      tester,
    ) async {
      await open(tester, coins: 300, gems: 6);
      await miss(tester);
      expect(find.text('SECOND CHANCE 1 OF 3'), findsNothing);
      expect(find.text('Second Chance 1 of 3'), findsOneWidget);
      expect(find.text('CONTINUE · 300 COINS'), findsOneWidget);
      expect(find.text('CONTINUE · 3 GEMS'), findsOneWidget);
      await tapAndSettle(tester, 'CONTINUE · 300 COINS');
      expect(simulation(tester).revives, 1);
      expect(simulation(tester).top.width, 5);
      expect(await balance(tester, gems: false), 0);

      await miss(tester);
      expect(find.text('Second Chance 2 of 3'), findsOneWidget);
      expect(find.text('CONTINUE · 600 COINS'), findsOneWidget);
      expect(enabled(tester, 'CONTINUE · 600 COINS'), isFalse);
      expect(find.text('CONTINUE · 6 GEMS'), findsOneWidget);
      await tapAndSettle(tester, 'CONTINUE · 6 GEMS');
      expect(simulation(tester).revives, 2);
      expect(simulation(tester).top.width, closeTo(25, 1e-9));
      expect(await balance(tester, gems: true), 0);

      await miss(tester);
      expect(find.text('Second Chance 3 of 3'), findsOneWidget);
      expect(find.text('CONTINUE · 1,200 COINS'), findsOneWidget);
      expect(find.text('CONTINUE · 12 GEMS'), findsOneWidget);
      await tapAndSettle(tester, 'WATCH AN AD TO CONTINUE');
      final sim = simulation(tester);
      expect(ads.shown, ['rewarded']);
      expect(sim.revives, 3);
      expect(sim.top.width, closeTo(90, 1e-9));
      expect(sim.result.revivesLeft, 0, reason: 'no fourth Second Chance');
    });

    testWidgets('ad closed early or failing: nothing consumed', (tester) async {
      await open(tester, coins: 300);
      await miss(tester);
      ads.nextShow = FakeShow.closeEarly;
      await tapAndSettle(tester, 'WATCH AN AD TO CONTINUE');
      expect(find.text('Second Chance 1 of 3'), findsOneWidget);
      expect(simulation(tester).revives, 0);

      await frames(tester, 5); // next ad preloaded
      ads.nextShow = FakeShow.failToShow;
      await tapAndSettle(tester, 'WATCH AN AD TO CONTINUE');
      expect(find.text('Second Chance 1 of 3'), findsOneWidget);
      expect(simulation(tester).revives, 0);

      // The price did not move: still the first one.
      await tapAndSettle(tester, 'CONTINUE · 300 COINS');
      expect(simulation(tester).revives, 1);
    });

    testWidgets('no fill: ad unavailable, counter unchanged', (tester) async {
      await open(tester, gems: 3, fill: false);
      await miss(tester);
      expect(find.text('AD UNAVAILABLE'), findsOneWidget);
      expect(enabled(tester, 'AD UNAVAILABLE'), isFalse);
      expect(simulation(tester).revives, 0);
      await tapAndSettle(tester, 'CONTINUE · 3 GEMS');
      expect(simulation(tester).revives, 1);
    });

    testWidgets('not enough Coins or Gems: buttons disabled, nothing used', (
      tester,
    ) async {
      await open(tester);
      await miss(tester);
      expect(enabled(tester, 'CONTINUE · 300 COINS'), isFalse);
      expect(enabled(tester, 'CONTINUE · 3 GEMS'), isFalse);
      await tester.tap(find.text('CONTINUE · 300 COINS'), warnIfMissed: false);
      await frames(tester, 5);
      expect(find.text('Second Chance 1 of 3'), findsOneWidget);
      expect(simulation(tester).revives, 0);
    });
  });

  group('Second Chance panel fits every iPhone', () {
    // Logical sizes: SE (3rd gen), 13 mini, 15, 16 Pro Max, plus a short
    // landscape-like height as a stress case.
    const sizes = {
      'iPhone SE': Size(375, 667),
      'iPhone 13 mini': Size(375, 812),
      'iPhone 15': Size(393, 852),
      'iPhone 16 Pro Max': Size(440, 956),
      'very short': Size(375, 560),
    };

    for (final locale in const [Locale('en'), Locale('fr')]) {
      for (final MapEntry(key: name, value: size) in sizes.entries) {
        testWidgets('$name, ${locale.languageCode}', (tester) async {
          tester.view.physicalSize = size * 3;
          tester.view.devicePixelRatio = 3;
          addTearDown(tester.view.reset);
          await tester.pumpWidget(
            ProviderScope(
              overrides: testOverrides(await testPreferences()),
              child: MaterialApp(
                theme: AppTheme.dark(),
                locale: locale,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: Scaffold(
                  body: Builder(
                    builder: (context) => SecondChancePanel(
                      fairnessNote: context.l10n.secondChanceLevelNote,
                      onRevive: () {},
                      onDecline: () {},
                      // Stand-in for the rewarded-ad option (4 buttons).
                      extraAction: NeonButton(
                        label: context.l10n.adsWatchToContinue,
                        icon: Icons.smart_display_rounded,
                        onPressed: () {},
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: 'no overflow');

          // Everything is on screen without scrolling.
          final screen = Offset.zero & size;
          final buttons = find.byType(NeonButton);
          expect(buttons, findsNWidgets(4));
          for (final element in buttons.evaluate()) {
            final box = element.renderObject! as RenderBox;
            final rect = box.localToGlobal(Offset.zero) & box.size;
            expect(
              screen.contains(rect.topLeft) &&
                  screen.contains(rect.bottomRight - const Offset(1, 1)),
              isTrue,
              reason: '$rect inside $screen',
            );
          }
          final scrollable = tester.state<ScrollableState>(
            find.byType(Scrollable).first,
          );
          expect(
            scrollable.position.maxScrollExtent,
            0,
            reason: 'fits without scrolling',
          );
          // Texts are complete (no ellipsis anywhere).
          for (final text in tester.widgetList<Text>(find.byType(Text))) {
            expect(text.overflow, isNot(TextOverflow.ellipsis));
          }
        });
      }
    }
  });
}
