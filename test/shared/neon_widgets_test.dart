import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:neon_tower/core/l10n/l10n.dart';
import 'package:neon_tower/shared/theme/app_theme.dart';
import 'package:neon_tower/shared/theme/neon_colors.dart';
import 'package:neon_tower/shared/widgets/neon_button.dart';
import 'package:neon_tower/shared/widgets/state_views.dart';

Widget _host(Widget child) => MaterialApp(
  theme: AppTheme.dark(),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: Center(child: child)),
);

void main() {
  test('theme is dark with the neon accents', () {
    final theme = AppTheme.dark();
    expect(theme.brightness, Brightness.dark);
    expect(theme.colorScheme.primary, NeonColors.cyan);
    expect(theme.colorScheme.secondary, NeonColors.magenta);
    expect(theme.scaffoldBackgroundColor, NeonColors.background);
  });

  testWidgets('NeonButton shows an uppercase label and reacts to taps', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      _host(NeonButton(label: 'Play', onPressed: () => taps++)),
    );
    expect(find.text('PLAY'), findsOneWidget);
    await tester.tap(find.byType(NeonButton));
    expect(taps, 1);
  });

  testWidgets('NeonButton meets the 44 pt touch target and is accessible', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(_host(NeonButton(label: 'Play', onPressed: () {})));
    expect(
      tester.getSize(find.byType(NeonButton)).height,
      greaterThanOrEqualTo(44),
    );
    expect(find.bySemanticsLabel('Play'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('disabled NeonButton ignores taps', (tester) async {
    await tester.pumpWidget(
      _host(const NeonButton(label: 'Play', onPressed: null)),
    );
    await tester.tap(find.byType(NeonButton), warnIfMissed: false);
    expect(tester.takeException(), isNull);
  });

  testWidgets('AppErrorView offers Retry', (tester) async {
    var retries = 0;
    await tester.pumpWidget(_host(AppErrorView(onRetry: () => retries++)));
    await tester.pumpAndSettle();
    expect(find.text('Something went wrong'), findsOneWidget);
    await tester.tap(find.text('RETRY'));
    expect(retries, 1);
  });

  testWidgets('AppLoadingView shows the localized label', (tester) async {
    await tester.pumpWidget(_host(const AppLoadingView()));
    await tester.pump();
    expect(find.text('Loading…'), findsOneWidget);
  });
}
