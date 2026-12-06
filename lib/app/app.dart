import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/l10n/l10n.dart';
import '../features/settings/domain/game_settings.dart';
import '../features/settings/presentation/settings_controller.dart';
import '../shared/theme/app_theme.dart';
import 'router/app_router.dart';

/// Root widget. Rebuilds when the language setting changes; the router
/// instance is kept, so the current screen is preserved.
class NeonTowerApp extends ConsumerWidget {
  const NeonTowerApp({super.key});

  /// Ordered so English, the fallback, comes first.
  static final supportedLocales = [
    for (final language in AppLanguage.values) language.locale,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final language = ref.watch(
      settingsControllerProvider.select((s) => s.language),
    );

    return MaterialApp.router(
      routerConfig: router,
      debugShowCheckedModeBanner: false,
      onGenerateTitle: (context) => context.l10n.appTitle,
      theme: AppTheme.dark(),
      themeMode: ThemeMode.dark,
      // null => follow the device language.
      locale: language?.locale,
      supportedLocales: supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      localeListResolutionCallback: resolveLocale,
      // Light status bar on every screen (the game is always dark).
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: child ?? const SizedBox.shrink(),
      ),
    );
  }

  /// Picks the first device locale whose language we support, else English.
  static Locale resolveLocale(
    List<Locale>? deviceLocales,
    Iterable<Locale> supported,
  ) {
    for (final device in deviceLocales ?? const <Locale>[]) {
      final language = AppLanguage.fromCode(device.languageCode);
      if (language != null) return language.locale;
    }
    return AppLanguage.values.first.locale;
  }
}
