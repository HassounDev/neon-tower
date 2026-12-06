import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:neon_tower/app/app.dart';
import 'package:neon_tower/features/home/presentation/home_screen.dart';
import 'package:neon_tower/features/infinity/data/shared_prefs_best_score_repository.dart';
import 'package:neon_tower/features/infinity/presentation/infinity_screen.dart';
import 'package:neon_tower/features/levels/presentation/levels_screen.dart';
import 'package:neon_tower/features/profile/presentation/profile_screen.dart';
import 'package:neon_tower/features/settings/data/shared_prefs_settings_repository.dart';
import 'package:neon_tower/features/settings/presentation/settings_screen.dart';
import 'package:neon_tower/shared/widgets/placeholder_screen.dart';

import '../helpers/test_app.dart';

void main() {
  /// Phone-sized surface (iPhone 15: 393 × 852 pt).
  void usePhoneSize(WidgetTester tester) {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  testWidgets('starts on the home screen in English', (tester) async {
    usePhoneSize(tester);
    await tester.pumpWidget(testApp(await testPreferences()));
    await tester.pumpAndSettle();

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text('NEON TOWER'), findsOneWidget);
    expect(find.text('PLAY'), findsOneWidget);
    expect(find.text('LEVELS'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('uses the saved language on the first frame', (tester) async {
    usePhoneSize(tester);
    final prefs = await testPreferences({
      SharedPrefsSettingsRepository.kLanguage: 'fr',
    });
    await tester.pumpWidget(testApp(prefs));
    await tester.pumpAndSettle();

    expect(find.text('JOUER'), findsOneWidget);
    expect(find.text('Empile. Brille. Grimpe.'), findsOneWidget);
  });

  testWidgets('Play starts an Infinity run; Quit returns home', (tester) async {
    usePhoneSize(tester);
    await tester.pumpWidget(testApp(await testPreferences()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('PLAY'));
    // The game loop always ticks: pump instead of settling.
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(find.byType(InfinityScreen), findsOneWidget);
    expect(find.text('TAP TO START'), findsOneWidget);

    await tester.tapAt(const Offset(200, 500));
    await tester.pump(const Duration(milliseconds: 20));
    await tester.tap(find.byTooltip('Pause'));
    await tester.pump();
    await tester.tap(find.text('QUIT'));
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(InfinityScreen), findsNothing);
  });

  for (final (label, title) in [
    ('Shop', 'Shop'),
    ('Missions', 'Missions'),
    ('Inventory', 'Inventory'),
  ]) {
    testWidgets('$label shortcut opens its (Phase 3–4) screen', (tester) async {
      usePhoneSize(tester);
      await tester.pumpWidget(testApp(await testPreferences()));
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel(label));
      await tester.pumpAndSettle();
      expect(find.byType(PlaceholderScreen), findsOneWidget);
      expect(find.widgetWithText(AppBar, title), findsOneWidget);
    });
  }

  testWidgets('Profile and Levels shortcuts open their screens', (
    tester,
  ) async {
    usePhoneSize(tester);
    await tester.pumpWidget(testApp(await testPreferences()));
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('Profile'));
    await tester.pumpAndSettle();
    expect(find.byType(ProfileScreen), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('LEVELS'));
    await tester.pumpAndSettle();
    expect(find.byType(LevelsScreen), findsOneWidget);
  });

  testWidgets('home shows the best Infinity score once there is one', (
    tester,
  ) async {
    usePhoneSize(tester);
    await tester.pumpWidget(
      testApp(await testPreferences({SharedPrefsBestScoreRepository.key: 42})),
    );
    await tester.pumpAndSettle();
    expect(find.text('BEST 42'), findsOneWidget);
  });

  testWidgets('settings button opens Settings', (tester) async {
    usePhoneSize(tester);
    await tester.pumpWidget(testApp(await testPreferences()));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
  });

  testWidgets('home fits a small iPhone (SE, 375 × 667) without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(750, 1334);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(testApp(await testPreferences()));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  group('resolveLocale', () {
    test('first supported device language wins', () {
      expect(
        NeonTowerApp.resolveLocale(const [
          Locale('de'),
          Locale('fr', 'CA'),
        ], NeonTowerApp.supportedLocales),
        const Locale('fr'),
      );
    });

    test('falls back to English', () {
      expect(
        NeonTowerApp.resolveLocale(const [
          Locale('ja'),
        ], NeonTowerApp.supportedLocales),
        const Locale('en'),
      );
      expect(
        NeonTowerApp.resolveLocale(null, NeonTowerApp.supportedLocales),
        const Locale('en'),
      );
    });
  });
}
