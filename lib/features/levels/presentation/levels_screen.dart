import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/l10n/l10n.dart';
import '../../../shared/theme/neon_colors.dart';
import '../../../shared/theme/neon_glow.dart';
import '../../../shared/theme/neon_spacing.dart';
import '../../../shared/widgets/neon_background.dart';
import '../../../shared/widgets/star_row.dart';
import '../domain/level_catalog.dart';
import '../domain/level_definition.dart';
import 'levels_providers.dart';
import 'world_theme.dart';

/// Level map: one section per world, a grid of levels with their stars.
class LevelsScreen extends ConsumerWidget {
  const LevelsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final catalog = ref.watch(levelCatalogProvider);
    final progress = ref.watch(levelProgressControllerProvider);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(l10n.homeLevels),
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: NeonSpacing.lg),
            child: Center(
              child: Row(
                children: [
                  const Icon(Icons.star_rounded, color: NeonColors.coin),
                  const SizedBox(width: NeonSpacing.xs),
                  Text(
                    '${progress.totalStars} / ${catalog.maxStars}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: NeonBackground(
        child: SafeArea(
          child: CustomScrollView(
            slivers: [
              for (var world = 1; world <= catalog.worldCount; world++) ...[
                SliverToBoxAdapter(
                  child: _WorldHeader(
                    world: world,
                    stars: progress.starsInWorld(catalog, world),
                    maxStars: catalog.world(world).length * 3,
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: NeonSpacing.lg,
                  ),
                  sliver: SliverGrid.count(
                    crossAxisCount: 5,
                    mainAxisSpacing: NeonSpacing.md,
                    crossAxisSpacing: NeonSpacing.md,
                    childAspectRatio: 0.8,
                    children: [
                      for (final level in catalog.world(world))
                        _LevelTile(
                          level: level,
                          stars: progress.starsOf(level.id),
                          unlocked: progress.isUnlocked(catalog, level.id),
                          current:
                              progress.nextToPlay(catalog) == level.id &&
                              !progress.isCompleted(level.id),
                        ),
                    ],
                  ),
                ),
              ],
              const SliverToBoxAdapter(
                child: SizedBox(height: NeonSpacing.xxl),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WorldHeader extends StatelessWidget {
  const _WorldHeader({
    required this.world,
    required this.stars,
    required this.maxStars,
  });

  final int world;
  final int stars;
  final int maxStars;

  @override
  Widget build(BuildContext context) {
    final theme = WorldTheme.of(world);
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        NeonSpacing.lg,
        NeonSpacing.xl,
        NeonSpacing.lg,
        NeonSpacing.md,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              WorldTheme.nameOf(context.l10n, world).toUpperCase(),
              style: text.titleLarge?.copyWith(
                color: theme.accent,
                shadows: NeonGlow.text(theme.accent, intensity: 0.5),
              ),
            ),
          ),
          Text('$stars / $maxStars', style: text.labelMedium),
          const SizedBox(width: NeonSpacing.xs),
          const Icon(Icons.star_rounded, size: 16, color: NeonColors.coin),
        ],
      ),
    );
  }
}

class _LevelTile extends StatelessWidget {
  const _LevelTile({
    required this.level,
    required this.stars,
    required this.unlocked,
    required this.current,
  });

  final LevelDefinition level;
  final int stars;
  final bool unlocked;
  final bool current;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final accent = WorldTheme.of(level.world).accent;
    final color = unlocked ? accent : NeonColors.textSecondary;
    final radius = BorderRadius.circular(NeonSpacing.radiusSm);

    return Semantics(
      button: unlocked,
      label: unlocked
          ? l10n.levelTileLabel(
              WorldTheme.nameOf(l10n, level.world),
              level.number,
              stars,
            )
          : l10n.levelTileLocked(
              WorldTheme.nameOf(l10n, level.world),
              level.number,
            ),
      excludeSemantics: true,
      child: Material(
        color: NeonColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: color.withValues(alpha: unlocked ? 1 : 0.3),
            width: current ? 2.5 : 1.5,
          ),
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: unlocked ? () => context.go(AppRoutes.level(level.id)) : null,
          child: Padding(
            padding: const EdgeInsets.all(NeonSpacing.xs),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FittedBox(
                  child: unlocked
                      ? Text(
                          '${level.number}',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(
                                color: color,
                                shadows: current
                                    ? NeonGlow.text(color, intensity: 0.6)
                                    : null,
                              ),
                        )
                      : Icon(Icons.lock_rounded, color: color),
                ),
                const SizedBox(height: NeonSpacing.xs),
                if (unlocked) FittedBox(child: StarRow(stars: stars, size: 12)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Kept public for the play screen: whether [id] can be played now.
bool isLevelPlayable(LevelCatalog catalog, LevelProgress progress, String id) =>
    catalog.byId(id) != null && progress.isUnlocked(catalog, id);
