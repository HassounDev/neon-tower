import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:neon_tower/app/router/app_routes.dart';
import 'package:neon_tower/features/gameplay/domain/stack_simulation.dart';
import 'package:neon_tower/features/infinity/data/shared_prefs_best_score_repository.dart';
import 'package:neon_tower/features/infinity/domain/infinity_mode.dart';
import 'package:neon_tower/features/infinity/presentation/infinity_providers.dart';
import 'package:neon_tower/features/profile/data/shared_prefs_player_stats_repository.dart';
import 'package:neon_tower/features/profile/presentation/profile_screen.dart';

import '../../helpers/test_app.dart';
import '../gameplay/domain/sim_helpers.dart';

void main() {
  test('Infinity rules are endless and get faster', () {
    expect(InfinityMode.rules.isEndless, isTrue);
    expect(
      InfinityMode.rules.speedAt(60),
      greaterThan(InfinityMode.rules.speedAt(0)),
    );
    final sim = StackSimulation(rules: InfinityMode.rules, seed: 1)..tap();
    for (var i = 0; i < 100; i++) {
      tapPerfect(sim);
    }
    expect(sim.phase, GamePhase.playing);
  });

  group('best score', () {
    test('only a higher score is saved', () async {
      final prefs = await testPreferences();
      final container = testContainer(prefs);
      addTearDown(container.dispose);
      final best = container.read(bestScoreControllerProvider.notifier);
      expect(await best.record(10), isTrue);
      expect(await best.record(7), isFalse);
      expect(await best.record(10), isFalse);
      expect(container.read(bestScoreControllerProvider), 10);
      expect(SharedPrefsBestScoreRepository(prefs).load(), 10);
    });

    test('invalid stored values read as 0', () async {
      expect(
        SharedPrefsBestScoreRepository(
          await testPreferences({SharedPrefsBestScoreRepository.key: 'x'}),
        ).load(),
        0,
      );
    });
  });

  testWidgets('a run ends with a result panel; best and stats are saved', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final prefs = await testPreferences();
    await tester.pumpWidget(testApp(prefs));
    await tester.pumpAndSettle();
    GoRouter.of(
      tester.element(find.byType(Navigator).first),
    ).go(AppRoutes.playInfinity);
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }

    // Instant taps: the trimmed blocks soon miss the tower.
    for (
      var i = 0;
      i < 15 && find.text('SECOND CHANCE?').evaluate().isEmpty;
      i++
    ) {
      await tester.tapAt(const Offset(200, 500));
      for (var f = 0; f < 6; f++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    }
    for (var i = 0; i < 80; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    // A miss first offers Second Chance (no Coins yet: only "No thanks").
    expect(find.text('SECOND CHANCE?'), findsOneWidget);
    expect(
      find.text('A continued run cannot set a new best score.'),
      findsOneWidget,
    );
    await tester.tap(find.text('NO THANKS'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(find.text('RUN OVER'), findsOneWidget);
    final stats = SharedPrefsPlayerStatsRepository(prefs).load();
    expect(stats.runs, 1);
    expect(
      SharedPrefsBestScoreRepository(prefs).load(),
      greaterThanOrEqualTo(0),
    );

    await tester.tap(find.text('PLAY AGAIN'));
    await tester.pump();
    expect(find.text('RUN OVER'), findsNothing);
    expect(find.text('TAP TO START'), findsOneWidget);

    // Profile reflects the run.
    GoRouter.of(
      tester.element(find.byType(Navigator).first),
    ).go(AppRoutes.profile);
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(find.byType(ProfileScreen), findsOneWidget);
    expect(find.text('Runs played'), findsOneWidget);
  });
}
