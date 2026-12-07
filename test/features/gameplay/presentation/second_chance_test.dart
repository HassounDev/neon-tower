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
      testWidgets('${method.name}: platform and next block x3', (tester) async {
        final sim = await reviveWith(tester, method);
        expect(sim.revived, isTrue);
        expect(sim.canRevive, isFalse, reason: 'one Second Chance per run');
        expect(sim.top.width, 18);
        expect(sim.top.center, 0);
        expect(sim.moving!.width, 18);
        expect(sim.result.revived, isTrue, reason: 'fairness caps apply');
      });
    }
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
