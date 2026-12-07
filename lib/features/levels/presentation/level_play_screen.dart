import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/l10n/l10n.dart';
import '../../../shared/theme/neon_colors.dart';
import '../../../shared/theme/neon_spacing.dart';
import '../../../shared/widgets/neon_background.dart';
import '../../../shared/widgets/neon_button.dart';
import '../../../shared/widgets/result_panel.dart';
import '../../../shared/widgets/star_row.dart';
import '../../ads/presentation/ads_providers.dart';
import '../../ads/presentation/rewarded_second_chance_button.dart';
import '../../gameplay/domain/run_result.dart';
import '../../gameplay/presentation/game_view.dart';
import '../../gameplay/presentation/second_chance_panel.dart';
import '../../infinity/presentation/infinity_providers.dart';
import '../../inventory/presentation/inventory_providers.dart';
import '../../profile/presentation/profile_providers.dart';
import '../../rewards/presentation/rewards_providers.dart';
import '../../wallet/domain/economy_config.dart';
import '../../wallet/presentation/wallet_widgets.dart';
import '../domain/level_definition.dart';
import 'levels_providers.dart';
import 'levels_screen.dart';
import 'world_theme.dart';

/// Plays one level, then shows the stars (or the failure) with next steps.
class LevelPlayScreen extends ConsumerStatefulWidget {
  const LevelPlayScreen({super.key, required this.levelId});

  final String levelId;

  @override
  ConsumerState<LevelPlayScreen> createState() => _LevelPlayScreenState();
}

class _LevelPlayScreenState extends ConsumerState<LevelPlayScreen> {
  int _attempt = 0;
  RunResult? _result;
  int _stars = 0;
  bool _improved = false;
  Reward _reward = Reward.none;
  GameViewHandle _handle = GameViewHandle();

  /// A failed run waiting for the Second Chance decision.
  RunResult? _pendingFailure;

  /// One rewarded-ad reward per Second Chance attempt (a new object for each
  /// failure, so the 2nd and 3rd Second Chances can also be paid by ad).
  Object _chanceTicket = Object();

  @override
  void didUpdateWidget(LevelPlayScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // "Next level" reuses this screen with another id: start fresh.
    if (oldWidget.levelId != widget.levelId) {
      _attempt = 0;
      _result = null;
      _stars = 0;
      _improved = false;
      _reward = Reward.none;
      _pendingFailure = null;
      _handle = GameViewHandle();
    }
  }

  void _onRunEnded(LevelDefinition level, RunResult result) {
    if (!result.completed && result.revivesLeft > 0) {
      setState(() {
        _pendingFailure = result;
        _chanceTicket = Object();
      });
      return;
    }
    _onFinished(level, result);
  }

  void _revive() {
    setState(() => _pendingFailure = null);
    _handle.revive();
  }

  void _declineSecondChance(LevelDefinition level) {
    final failure = _pendingFailure;
    setState(() => _pendingFailure = null);
    if (failure != null) _onFinished(level, failure);
  }

  Future<void> _onFinished(LevelDefinition level, RunResult result) async {
    // Fairness: a run continued with Second Chance completes the level but
    // earns at most one star.
    final earned = level.starsFor(result);
    final stars = result.revived ? min(earned, 1) : earned;
    setState(() {
      _result = result;
      _stars = stars;
    });
    ref.read(adsControllerProvider.notifier).recordCompletedRun();
    final progress = ref.read(levelProgressControllerProvider.notifier);
    final previousStars = ref
        .read(levelProgressControllerProvider)
        .starsOf(level.id);
    final improved = await progress.record(level.id, stars);
    await ref.read(playerStatsControllerProvider.notifier).record(result);
    final reward = await ref
        .read(runRewardsProvider)
        .forLevel(
          result: result,
          levelId: level.id,
          world: level.world,
          previousStars: previousStars,
          newStars: max(previousStars, stars),
          infinityBest: ref.read(bestScoreControllerProvider),
          totalStars: ref.read(levelProgressControllerProvider).totalStars,
        );
    if (!mounted) return;
    setState(() {
      _improved = improved;
      _reward = reward;
    });
  }

  void _retry() => setState(() {
    _attempt++;
    _result = null;
    _stars = 0;
    _improved = false;
    _reward = Reward.none;
    _pendingFailure = null;
    _handle = GameViewHandle();
  });

  /// Leaving the result: the only moment an interstitial may appear (AD4).
  Future<void> _leaveResults(VoidCallback next) async {
    await ref.read(adsControllerProvider.notifier).maybeShowInterstitial();
    if (mounted) next();
  }

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(levelCatalogProvider);
    final progress = ref.watch(levelProgressControllerProvider);
    final level = catalog.byId(widget.levelId);
    // Unknown or still locked (e.g. a stale deep link): back to the map.
    if (level == null || !isLevelPlayable(catalog, progress, level.id)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.go(AppRoutes.levels);
      });
      return const Scaffold(body: NeonBackground(child: SizedBox.expand()));
    }

    final theme = WorldTheme.of(level.world);
    final result = _result;
    return Scaffold(
      body: NeonBackground(
        child: Stack(
          fit: StackFit.expand,
          children: [
            GameView(
              key: ValueKey('${level.id}#$_attempt'),
              rules: level.toRules(),
              seed: catalog.indexOf(level.id) * 7919 + _attempt,
              palette: paletteFor(
                ref.watch(equippedSkinProvider),
                theme.palette,
              ),
              handle: _handle,
              onFinished: (r) => _onRunEnded(level, r),
              onQuit: () => context.go(AppRoutes.levels),
            ),
            SafeArea(
              child: Align(
                alignment: AlignmentDirectional.topEnd,
                child: Padding(
                  padding: const EdgeInsets.all(NeonSpacing.md),
                  child: Text(
                    context.l10n.levelLabel(level.number),
                    style: Theme.of(
                      context,
                    ).textTheme.labelMedium?.copyWith(color: theme.accent),
                  ),
                ),
              ),
            ),
            if (_pendingFailure != null)
              SecondChancePanel(
                fairnessNote: context.l10n.secondChanceLevelNote,
                used: _pendingFailure!.revives,
                maxUses:
                    _pendingFailure!.revives + _pendingFailure!.revivesLeft,
                onRevive: _revive,
                onDecline: () => _declineSecondChance(level),
                extraAction: RewardedSecondChanceButton(
                  runTicket: _chanceTicket,
                  onRevive: _revive,
                ),
              ),
            if (result != null) _resultPanel(context, level, result),
          ],
        ),
      ),
    );
  }

  Widget _resultPanel(
    BuildContext context,
    LevelDefinition level,
    RunResult result,
  ) {
    final l10n = context.l10n;
    final next = ref.read(levelCatalogProvider).next(level.id);
    if (!result.completed) {
      return ResultPanel(
        title: l10n.levelFailed,
        color: NeonColors.danger,
        content: [
          ResultLine(
            label: l10n.resultHeight,
            value: '${result.height} / ${level.targetHeight}',
          ),
          ResultLine(label: l10n.resultScore, value: '${result.score}'),
          if (!_reward.isEmpty) ...[
            const SizedBox(height: NeonSpacing.md),
            RewardLine(coins: _reward.coins, gems: _reward.gems),
          ],
        ],
        actions: [
          NeonButton(
            label: l10n.actionRetry,
            icon: Icons.refresh_rounded,
            onPressed: () => _leaveResults(_retry),
          ),
          NeonButton(
            label: l10n.homeLevels,
            icon: Icons.layers,
            variant: NeonButtonVariant.secondary,
            color: NeonColors.violet,
            onPressed: () => _leaveResults(() => context.go(AppRoutes.levels)),
          ),
        ],
      );
    }
    return ResultPanel(
      title: l10n.levelComplete,
      color: WorldTheme.of(level.world).accent,
      content: [
        StarRow(stars: _stars, size: 44),
        if (_improved) ...[
          const SizedBox(height: NeonSpacing.sm),
          Text(
            l10n.resultNewBest.toUpperCase(),
            style: Theme.of(
              context,
            ).textTheme.labelLarge?.copyWith(color: NeonColors.coin),
          ),
        ],
        if (!_reward.isEmpty) ...[
          const SizedBox(height: NeonSpacing.md),
          RewardLine(coins: _reward.coins, gems: _reward.gems),
        ],
        const SizedBox(height: NeonSpacing.lg),
        ResultLine(label: l10n.resultScore, value: '${result.score}'),
        ResultLine(
          label: l10n.resultPerfects,
          value: '${result.perfects} / ${result.height}',
        ),
        ResultLine(
          label: l10n.levelStarGoals,
          value: '${level.twoStarPerfects} · ${level.threeStarPerfects}',
        ),
      ],
      actions: [
        if (next != null)
          NeonButton(
            label: l10n.levelNext,
            icon: Icons.arrow_forward_rounded,
            onPressed: () =>
                _leaveResults(() => context.go(AppRoutes.level(next.id))),
          ),
        NeonButton(
          label: l10n.actionRetry,
          icon: Icons.refresh_rounded,
          variant: NeonButtonVariant.secondary,
          onPressed: () => _leaveResults(_retry),
        ),
        NeonButton(
          label: l10n.homeLevels,
          icon: Icons.layers,
          variant: NeonButtonVariant.secondary,
          color: NeonColors.violet,
          onPressed: () => _leaveResults(() => context.go(AppRoutes.levels)),
        ),
      ],
    );
  }
}
