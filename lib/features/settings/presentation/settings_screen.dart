import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/environment/app_environment.dart';
import '../../../core/l10n/l10n.dart';
import '../../../infrastructure/haptics/haptics_service.dart';
import '../../../shared/theme/neon_spacing.dart';
import '../../../shared/widgets/neon_background.dart';
import '../../ads/presentation/ads_providers.dart';
import '../domain/game_settings.dart';
import 'settings_controller.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final settings = ref.watch(settingsControllerProvider);
    final controller = ref.read(settingsControllerProvider.notifier);
    final ads = ref.watch(adsControllerProvider);
    final development = ref.watch(appEnvironmentProvider).isDevelopment;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: Text(l10n.settingsTitle)),
      body: NeonBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(NeonSpacing.lg),
            children: [
              ListTile(
                leading: const Icon(Icons.account_circle_outlined),
                title: Text(l10n.settingsAccount),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.go(AppRoutes.account),
              ),
              const Divider(height: NeonSpacing.xl),
              SwitchListTile(
                secondary: const Icon(Icons.volume_up),
                title: Text(l10n.settingsSound),
                value: settings.soundEnabled,
                onChanged: controller.setSoundEnabled,
              ),
              SwitchListTile(
                secondary: const Icon(Icons.vibration),
                title: Text(l10n.settingsHaptics),
                value: settings.hapticsEnabled,
                onChanged: (enabled) {
                  // Turning haptics on gives a sample of the feedback.
                  if (enabled) ref.read(hapticsServiceProvider).selection();
                  controller.setHapticsEnabled(enabled);
                },
              ),
              const Divider(height: NeonSpacing.xl),
              ListTile(
                leading: const Icon(Icons.language),
                title: Text(l10n.settingsLanguage),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: NeonSpacing.lg),
                child: SegmentedButton<_LanguageChoice>(
                  showSelectedIcon: false,
                  segments: [
                    for (final choice in _LanguageChoice.values)
                      ButtonSegment(
                        value: choice,
                        label: Text(
                          choice.language?.nativeName ??
                              l10n.settingsLanguageSystem,
                        ),
                      ),
                  ],
                  selected: {_LanguageChoice.of(settings.language)},
                  onSelectionChanged: (selection) =>
                      controller.setLanguage(selection.single.language),
                ),
              ),
              // Required by UMP in GDPR regions: change or withdraw consent.
              if (ads.consent.privacyOptionsRequired || development)
                const Divider(height: NeonSpacing.xl),
              if (ads.consent.privacyOptionsRequired)
                ListTile(
                  leading: const Icon(Icons.privacy_tip_outlined),
                  title: Text(l10n.settingsAdPrivacy),
                  onTap: () => ref
                      .read(adsControllerProvider.notifier)
                      .showPrivacyOptions(),
                ),
              if (development)
                ListTile(
                  leading: const Icon(Icons.bug_report_outlined),
                  title: Text(l10n.settingsAdsDiagnostics),
                  onTap: () => context.go(AppRoutes.adsDiagnostics),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// [AppLanguage] plus "follow the device" (SegmentedButton needs non-null
/// values).
enum _LanguageChoice {
  system(null),
  en(AppLanguage.en),
  fr(AppLanguage.fr);

  const _LanguageChoice(this.language);

  final AppLanguage? language;

  static _LanguageChoice of(AppLanguage? language) =>
      values.firstWhere((c) => c.language == language);
}
