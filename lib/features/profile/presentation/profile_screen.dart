import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../shared/theme/neon_colors.dart';
import '../../../shared/theme/neon_glow.dart';
import '../../../shared/theme/neon_spacing.dart';
import '../../../shared/widgets/neon_background.dart';
import '../../infinity/presentation/infinity_providers.dart';
import '../../levels/presentation/levels_providers.dart';
import 'profile_providers.dart';

/// Local player statistics (cloud sync arrives in Phase 4).
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final stats = ref.watch(playerStatsControllerProvider);
    final best = ref.watch(bestScoreControllerProvider);
    final catalog = ref.watch(levelCatalogProvider);
    final progress = ref.watch(levelProgressControllerProvider);
    final completed = catalog.levels
        .where((l) => progress.isCompleted(l.id))
        .length;
    final hours = stats.playTime.inHours;
    final minutes = stats.playTime.inMinutes % 60;

    final rows = [
      (Icons.all_inclusive, l10n.profileBestScore, '$best'),
      (
        Icons.star_rounded,
        l10n.profileStars,
        '${progress.totalStars} / ${catalog.maxStars}',
      ),
      (
        Icons.layers,
        l10n.profileLevelsCompleted,
        '$completed / ${catalog.levels.length}',
      ),
      (Icons.replay_rounded, l10n.profileRuns, '${stats.runs}'),
      (Icons.view_agenda_rounded, l10n.profileBlocks, '${stats.blocks}'),
      (Icons.auto_awesome, l10n.profilePerfects, '${stats.perfects}'),
      (
        Icons.percent_rounded,
        l10n.profilePerfectRate,
        '${(stats.perfectRate * 100).round()} %',
      ),
      (Icons.bolt_rounded, l10n.resultBestCombo, '${stats.bestCombo}'),
      (
        Icons.timer_outlined,
        l10n.profilePlayTime,
        l10n.profilePlayTimeValue(hours, minutes),
      ),
    ];

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: Text(l10n.homeProfile)),
      body: NeonBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(NeonSpacing.lg),
            children: [
              for (final (icon, label, value) in rows)
                Padding(
                  padding: const EdgeInsets.only(bottom: NeonSpacing.sm),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: NeonColors.surface,
                      borderRadius: BorderRadius.circular(NeonSpacing.radiusSm),
                      border: Border.all(
                        color: NeonColors.violet.withValues(alpha: 0.4),
                      ),
                    ),
                    child: ListTile(
                      leading: Icon(icon),
                      title: Text(label),
                      trailing: Text(
                        value,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: NeonColors.cyan,
                              shadows: NeonGlow.text(
                                NeonColors.cyan,
                                intensity: 0.3,
                              ),
                            ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
