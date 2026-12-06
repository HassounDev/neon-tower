import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:neon_tower/app/router/app_routes.dart';
import 'package:neon_tower/features/levels/data/shared_prefs_level_progress_repository.dart';
import 'package:neon_tower/features/levels/domain/level_catalog.dart';
import 'package:neon_tower/features/levels/domain/level_definition.dart';
import 'package:neon_tower/features/levels/presentation/level_play_screen.dart';
import 'package:neon_tower/features/levels/presentation/levels_providers.dart';
import 'package:neon_tower/features/levels/presentation/levels_screen.dart';
import 'package:neon_tower/features/profile/data/shared_prefs_player_stats_repository.dart';
import 'package:neon_tower/features/wallet/domain/economy_config.dart';
import 'package:neon_tower/features/wallet/domain/wallet.dart';
import 'package:neon_tower/features/wallet/presentation/wallet_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/test_app.dart';

/// Two tiny levels where every drop is perfect.
LevelDefinition easy(int number) => LevelDefinition(
  id: LevelDefinition.idFor(1, number),
  world: 1,
  number: number,
  targetHeight: 2,
  startWidth: 50,
  baseSpeed: 30,
  speedPerBlock: 0,
  maxSpeed: 30,
  perfectTolerance: 200,
  twoStarPerfects: 1,
  threeStarPerfects: 2,
);

void main() {
  final testCatalog = LevelCatalog([easy(1), easy(2)]);

  Future<SharedPreferences> openLevels(
    WidgetTester tester, {
    Map<String, Object> values = const {},
    bool testLevels = false,
  }) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final prefs = await testPreferences(values);
    await tester.pumpWidget(
      testApp(
        prefs,
        extra: [
          if (testLevels) levelCatalogProvider.overrideWithValue(testCatalog),
        ],
      ),
    );
    await tester.pumpAndSettle();
    GoRouter.of(
      tester.element(find.byType(Navigator).first),
    ).go(AppRoutes.levels);
    await tester.pumpAndSettle();
    return prefs;
  }

  /// The game loop always ticks, so pumpAndSettle never settles while a game
  /// is on screen: pump through page transitions instead.
  Future<void> transition(WidgetTester tester) async {
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  Future<void> frames(WidgetTester tester, int count) async {
    for (var i = 0; i < count; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  testWidgets('map shows worlds, stars and locks', (tester) async {
    await openLevels(
      tester,
      values: {SharedPrefsLevelProgressRepository.key: '{"w1-l01": 2}'},
    );
    expect(find.byType(LevelsScreen), findsOneWidget);
    expect(find.text('NEON CITY'), findsOneWidget);
    expect(find.text('2 / 90'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Neon City, level 1, 2 stars'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Neon City, level 2, 0 stars'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Neon City, level 3, locked'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('locked levels cannot be opened, even by link', (tester) async {
    await openLevels(tester);
    await tester.tap(find.bySemanticsLabel('Neon City, level 2, locked'));
    await tester.pumpAndSettle();
    expect(find.byType(LevelPlayScreen), findsNothing);

    GoRouter.of(
      tester.element(find.byType(Navigator).first),
    ).go(AppRoutes.level('w1-l05'));
    await tester.pumpAndSettle();
    expect(find.byType(LevelsScreen), findsOneWidget);
    expect(find.byType(LevelPlayScreen), findsNothing);
  });

  testWidgets('complete a level: stars saved, next level unlocked', (
    tester,
  ) async {
    final prefs = await openLevels(tester, testLevels: true);
    await tester.tap(find.bySemanticsLabel('Neon City, level 1, 0 stars'));
    await transition(tester);
    expect(find.byType(LevelPlayScreen), findsOneWidget);
    expect(find.text('Level 1'), findsOneWidget);

    for (var i = 0; i < 3; i++) {
      await tester.tapAt(const Offset(200, 500));
      await frames(tester, 12);
    }
    await frames(tester, 80);
    expect(find.text('LEVEL COMPLETE'), findsOneWidget);
    expect(find.bySemanticsLabel('3 / 3'), findsOneWidget);
    expect(find.text('NEW BEST!'), findsOneWidget);
    expect(
      SharedPrefsLevelProgressRepository(prefs).load().starsOf('w1-l01'),
      3,
    );
    expect(SharedPrefsPlayerStatsRepository(prefs).load().runs, 1);

    await tester.tap(find.text('NEXT LEVEL'));
    await transition(tester);
    expect(find.text('Level 2'), findsOneWidget);
    expect(find.text('LEVEL COMPLETE'), findsNothing);
    expect(find.text('TAP TO START'), findsOneWidget);
  });

  testWidgets('Second Chance: pay 300 Coins, continue, finish with 1 star', (
    tester,
  ) async {
    // Level 1 of a catalog where the first block always misses, then (after
    // the revive) every drop is perfect.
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
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final prefs = await testPreferences();
    await tester.pumpWidget(
      testApp(
        prefs,
        extra: [levelCatalogProvider.overrideWithValue(missThenPerfect)],
      ),
    );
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
            reward: const Reward(coins: 300),
            sourceRef: 'test',
          ),
    );
    GoRouter.of(
      tester.element(find.byType(Navigator).first),
    ).go(AppRoutes.level('w1-l01'));
    await transition(tester);

    await tester.tapAt(const Offset(200, 500)); // start
    await frames(tester, 3);
    await tester.tapAt(const Offset(200, 500)); // miss
    await frames(tester, 80);
    expect(find.text('SECOND CHANCE?'), findsOneWidget);
    expect(
      find.text('A continued run can complete the level with 1 star only.'),
      findsOneWidget,
    );
    await tester.tap(find.text('CONTINUE · 300 COINS'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await frames(tester, 5);
    expect(find.text('SECOND CHANCE?'), findsNothing);
    expect(
      (await tester.runAsync(
        () => container.read(ledgerRepositoryProvider).balance(),
      ))!.coins,
      0,
    );
  });

  testWidgets('quit from the pause menu returns to the map', (tester) async {
    await openLevels(tester);
    await tester.tap(find.bySemanticsLabel('Neon City, level 1, 0 stars'));
    await transition(tester);
    await tester.tapAt(const Offset(200, 500));
    await frames(tester, 3);
    await tester.tap(find.byTooltip('Pause'));
    await tester.pump();
    await tester.tap(find.text('QUIT'));
    await transition(tester);
    expect(find.byType(LevelsScreen), findsOneWidget);
  });
}
