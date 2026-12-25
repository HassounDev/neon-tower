import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:neon_tower/app/router/app_router.dart';
import 'package:neon_tower/app/router/app_routes.dart';
import 'package:neon_tower/features/settings/data/shared_prefs_settings_repository.dart';
import 'package:neon_tower/infrastructure/links/external_links.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/fakes.dart';
import '../../../helpers/test_app.dart';

void main() {
  Future<SharedPreferences> openSettings(
    WidgetTester tester, {
    FakeHapticsService? haptics,
    FakeExternalLinkOpener? links,
    Map<String, Object> values = const {},
  }) async {
    final prefs = await testPreferences(values);
    await tester.pumpWidget(
      testApp(
        prefs,
        haptics: haptics,
        extra: [
          externalLinkOpenerProvider.overrideWithValue(
            links ?? FakeExternalLinkOpener(),
          ),
        ],
      ),
    );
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

  testWidgets('privacy policy opens the public page, or shows its address', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final links = FakeExternalLinkOpener();
    await openSettings(tester, links: links);

    await tester.tap(find.text('Privacy policy'));
    await tester.pumpAndSettle();
    expect(links.opened, [
      Uri.parse('https://hassoundev.github.io/privacy.html'),
    ]);
    expect(find.byType(SnackBar), findsNothing);

    links.result = false;
    await tester.tap(find.text('Privacy policy'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('https://hassoundev.github.io/privacy.html'),
      findsOneWidget,
    );
  });

  testWidgets('open-source licences are shown', (tester) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await openSettings(tester);

    await tester.tap(find.text('Open-source licences'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(LicensePage), findsOneWidget);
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
