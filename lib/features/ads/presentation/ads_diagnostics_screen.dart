import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../infrastructure/ads/ads_gateway.dart';
import '../../../shared/theme/neon_spacing.dart';
import '../../../shared/widgets/neon_background.dart';
import '../domain/ad_policy.dart';
import '../domain/ads_config.dart';
import 'ads_providers.dart';

/// Development builds only (Settings › Ads diagnostics): consent, SDK and
/// adapter states, placements, pacing, Ad Inspector. Developer tool, so not
/// translated.
class AdsDiagnosticsScreen extends ConsumerWidget {
  const AdsDiagnosticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(adsControllerProvider);
    final config = ref.watch(adsConfigProvider);
    final controller = ref.read(adsControllerProvider.notifier);
    final theme = Theme.of(context);

    Widget section(String title) => Padding(
      padding: const EdgeInsets.only(top: NeonSpacing.lg, bottom: 4),
      child: Text(title, style: theme.textTheme.titleMedium),
    );
    Widget line(String label, Object? value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(label, style: theme.textTheme.bodySmall),
          ),
          Expanded(
            flex: 3,
            child: SelectableText(
              '${value ?? '—'}',
              style: theme.textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
    List<Widget> slot(String name, SlotStatus slot) => [
      section(name),
      line('State', slot.state.name),
      line('Blocked by', slot.blocked?.name),
      line(
        'Loads / failures / shows',
        '${slot.loads} / ${slot.failures} / ${slot.shows}',
      ),
      line('Last error', slot.lastError),
    ];

    Future<void> inspector() async {
      final error = await controller.openAdInspector();
      if (error != null && context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Ad Inspector: $error')));
      }
    }

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: const Text('Ads diagnostics')),
      body: NeonBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(NeonSpacing.lg),
            children: [
              line('Mode', 'Google test ads only'),
              line('Production ads approved', productionAdsApproved),
              section('Consent (UMP)'),
              line('Status', s.consent.status.name),
              line('Can request ads', s.consent.canRequestAds),
              line(
                'Privacy options required',
                s.consent.privacyOptionsRequired,
              ),
              line('Error', s.consent.error),
              line('ATT', 'not requested (AD2: only if required)'),
              section('SDK'),
              line('Initialized', s.sdk != null),
              line('Version', s.sdk?.version),
              line('Error', s.sdkError),
              for (final a in s.sdk?.adapters ?? const <AdapterInfo>[])
                line(
                  a.name,
                  '${a.ready ? 'ready' : 'NOT READY'} · '
                  '${a.latency.toStringAsFixed(2)} s'
                  '${a.description.isEmpty ? '' : ' · ${a.description}'}',
                ),
              ...slot('Rewarded · Second Chance', s.rewarded),
              ...slot('Interstitial · after results', s.interstitial),
              section('Pacing'),
              line('Completed runs', s.pacing.completedRuns),
              line('Runs since interstitial', s.pacing.runsSinceInterstitial),
              line('Last full-screen ad', s.pacing.lastFullScreenAt?.toLocal()),
              line(
                'Last opportunity',
                s.lastInterstitialDecision?.name ?? 'shown',
              ),
              section('Config (${AdsConfig.parameterKey})'),
              line('Enabled', config.enabled),
              line('Rewarded Second Chance', config.rewardedSecondChance),
              line('Interstitial', config.interstitialEnabled),
              line(
                'Every N completed runs',
                config.interstitialEveryCompletedRuns,
              ),
              line('Min interval (s)', config.interstitialMinIntervalSeconds),
              line(
                'First after N runs',
                config.interstitialFirstAfterCompletedRuns,
              ),
              const SizedBox(height: NeonSpacing.lg),
              FilledButton.icon(
                onPressed: s.sdk == null ? null : inspector,
                icon: const Icon(Icons.manage_search),
                label: const Text('Open Ad Inspector'),
              ),
              const SizedBox(height: NeonSpacing.sm),
              OutlinedButton(
                onPressed: controller.showPrivacyOptions,
                child: const Text('Privacy options form'),
              ),
              const SizedBox(height: NeonSpacing.sm),
              OutlinedButton(
                onPressed: controller.resetConsent,
                child: const Text('Reset consent (asked again next launch)'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
