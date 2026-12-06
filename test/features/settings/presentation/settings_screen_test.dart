import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:neon_tower/app/router/app_router.dart';
import 'package:neon_tower/app/router/app_routes.dart';
import 'package:neon_tower/features/settings/data/shared_prefs_settings_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/fakes.dart';
import '../../../helpers/test_app.dart';

void main() {
  Future<SharedPreferences> openSettings(
    WidgetTester tester, {
    FakeHapticsService? haptics,
    Map<String, Object> values = const {},
  }) async {
    final prefs = await testPreferences(values);
    await tester.pumpWidget(testApp(prefs, haptics: haptics));
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(Navigator).first);
    GoRouter.of(context).go(AppRoutes.settings);
    await tester.pumpAndSettle();
    return prefs;
  }

  testWidgets('sound switch is persisted', (tester) async {
    final prefs = await openSettings(tester);

    await tester.tap(find.text('Sound effects'));
    await tester.pumpAndSettle();
    expect(prefs.getBool(SharedPrefsSettingsRepository.kSound), isFalse);
  });

  testWidgets('turning haptics on plays a sample, off does not', (
    tester,
  ) async {
    final haptics = FakeHapticsService();
    final prefs = await openSettings(tester, haptics: haptics);

    await tester.tap(find.text('Haptics')); // on → off
    await tester.pumpAndSettle();
    expect(haptics.played, isEmpty);
    expect(prefs.getBool(SharedPrefsSettingsRepository.kHaptics), isFalse);

    await tester.tap(find.text('Haptics')); // off → on
    await tester.pumpAndSettle();
    expect(haptics.played, ['selection']);
  });

  testWidgets('choosing Français switches the UI live', (tester) async {
    final prefs = await openSettings(tester);

    await tester.tap(find.text('Français'));
    await tester.pumpAndSettle();
    expect(find.text('Réglages'), findsOneWidget);
    expect(prefs.getString(SharedPrefsSettingsRepository.kLanguage), 'fr');

    await tester.tap(find.text('Système'));
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsOneWidget);
    expect(prefs.containsKey(SharedPrefsSettingsRepository.kLanguage), isFalse);
  });

  test('router is created once per container', () async {
    final container = testContainer(await testPreferences());
    addTearDown(container.dispose);
    expect(
      identical(
        container.read(appRouterProvider),
        container.read(appRouterProvider),
      ),
      isTrue,
    );
  });
}
