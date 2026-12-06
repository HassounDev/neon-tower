import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:neon_tower/core/l10n/l10n.dart';
import 'package:neon_tower/features/gameplay/domain/game_rules.dart';
import 'package:neon_tower/features/gameplay/domain/run_result.dart';
import 'package:neon_tower/features/gameplay/presentation/game_view.dart';
import 'package:neon_tower/infrastructure/audio/sound_service.dart';
import 'package:neon_tower/shared/theme/app_theme.dart';

import '../../../helpers/fakes.dart';
import '../../../helpers/test_app.dart';

const alwaysPerfect = GameRules(perfectTolerance: 200, targetHeight: 3);

/// Narrow tower: the first moving block starts entirely beside it.
const alwaysMiss = GameRules(startWidth: 6);

void main() {
  late List<RunResult> results;
  late int quits;
  late FakeSoundService sound;
  late FakeHapticsService haptics;

  Future<void> pumpGame(WidgetTester tester, GameRules rules) async {
    results = [];
    quits = 0;
    sound = FakeSoundService();
    haptics = FakeHapticsService();
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: testOverrides(
          await testPreferences(),
          sound: sound,
          haptics: haptics,
        ),
        child: MaterialApp(
          theme: AppTheme.dark(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: GameView(
              rules: rules,
              seed: 1,
              bestScore: 12,
              onFinished: results.add,
              onQuit: () => quits++,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Future<void> frames(WidgetTester tester, int count) async {
    for (var i = 0; i < count; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  Future<void> tapScreen(WidgetTester tester) async {
    await tester.tapAt(const Offset(200, 500));
    await frames(tester, 3);
  }

  testWidgets('tap to start, play to the target, report the result', (
    tester,
  ) async {
    await pumpGame(tester, alwaysPerfect);
    expect(find.text('TAP TO START'), findsOneWidget);
    expect(find.text('0 / 3'), findsOneWidget);

    await tapScreen(tester);
    expect(find.text('TAP TO START'), findsNothing);
    expect(find.byTooltip('Pause'), findsOneWidget);

    for (var i = 0; i < 3; i++) {
      await frames(tester, 10);
      await tapScreen(tester);
    }
    expect(find.text('3 / 3'), findsOneWidget);
    expect(find.text('Perfect ×3'), findsOneWidget);
    expect(results, isEmpty, reason: 'reported after the finish delay');

    await frames(tester, 70);
    expect(results.single.completed, isTrue);
    expect(results.single.perfects, 3);
    expect(sound.played.last, SoundEffect.levelComplete);
    expect(haptics.played, isNotEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a miss ends the run with a failed result', (tester) async {
    await pumpGame(tester, alwaysMiss);
    expect(find.text('Best 12'), findsOneWidget);
    await tapScreen(tester);
    await tapScreen(tester);
    await frames(tester, 70);
    expect(results.single.completed, isFalse);
    expect(results.single.height, 0);
    expect(sound.played, contains(SoundEffect.gameOver));
  });

  testWidgets('pause stops the game; resume and quit work', (tester) async {
    await pumpGame(tester, alwaysPerfect);
    await tapScreen(tester);
    await tester.tap(find.byTooltip('Pause'));
    await tester.pump();
    expect(find.text('PAUSED'), findsOneWidget);

    // Taps on the paused game do nothing.
    await tester.tapAt(const Offset(200, 200));
    await frames(tester, 30);
    expect(find.text('0 / 3'), findsOneWidget);

    await tester.tap(find.text('RESUME'));
    await frames(tester, 2);
    expect(find.text('PAUSED'), findsNothing);

    await tester.tap(find.byTooltip('Pause'));
    await tester.pump();
    await tester.tap(find.text('QUIT'));
    expect(quits, 1);
  });

  testWidgets('leaving the app pauses a running game', (tester) async {
    await pumpGame(tester, alwaysPerfect);
    await tapScreen(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    expect(find.text('PAUSED'), findsOneWidget);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(find.text('PAUSED'), findsOneWidget, reason: 'player resumes');
  });
}
