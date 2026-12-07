import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/time/clock.dart';
import '../../../shared/theme/neon_colors.dart';
import '../../../shared/theme/neon_glow.dart';
import '../../../shared/theme/neon_spacing.dart';
import '../../../shared/widgets/neon_background.dart';
import '../../../shared/widgets/neon_button.dart';
import '../../../shared/widgets/result_panel.dart';
import '../../ads/presentation/ads_providers.dart';
import '../../ads/presentation/rewarded_second_chance_button.dart';
import '../../gameplay/domain/run_result.dart';
import '../../gameplay/presentation/game_view.dart';
import '../../gameplay/presentation/second_chance_panel.dart';
import '../../inventory/presentation/inventory_providers.dart';
import '../../levels/presentation/levels_providers.dart';
import '../../profile/presentation/profile_providers.dart';
import '../../rewards/presentation/rewards_providers.dart';
import '../../wallet/domain/economy_config.dart';
import '../../wallet/presentation/wallet_widgets.dart';
import '../domain/infinity_mode.dart';
import 'infinity_providers.dart';

/// Endless run; the result shows the score against the best.
class InfinityScreen extends ConsumerStatefulWidget {
  const InfinityScreen({super.key});

  @override
  ConsumerState<InfinityScreen> createState() => _InfinityScreenState();
}

class _InfinityScreenState extends ConsumerState<InfinityScreen> {
  late int _seed = _newSeed();
  int _attempt = 0;
  RunResult? _result;
  bool _newBest = false;
  Reward _reward = Reward.none;
  GameViewHandle _handle = GameViewHandle();

  /// A failed run waiting for the Second Chance decision.
  RunResult? _pendingFailure;

  /// One rewarded-ad reward per Second Chance attempt.
  Object _chanceTicket = Object();

  void _onRunEnded(RunResult result) {
    if (result.revivesLeft > 0) {
      setState(() {
        _pendingFailure = result;
        _chanceTicket = Object();
      });
      return;
    }
    _onFinished(result);
  }

  void _revive() {
    setState(() => _pendingFailure = null);
    _handle.revive();
  }

  void _declineSecondChance() {
    final failure = _pendingFailure;
    setState(() => _pendingFailure = null);
    if (failure != null) _onFinished(failure);
  }

  /// Leaving the result: the only moment an interstitial may appear (AD4).
  Future<void> _leaveResults(VoidCallback next) async {
    await ref.read(adsControllerProvider.notifier).maybeShowInterstitial();
    if (mounted) next();
  }

  /// A different tower every run (seeded from the clock; fixed in tests).
  int _newSeed() =>
      ref.read(clockProvider)().microsecondsSinceEpoch & 0x7fffffff;

  Future<void> _onFinished(RunResult result) async {
    setState(() => _result = result);
    ref.read(adsControllerProvider.notifier).recordCompletedRun();
    // Fairness: a run continued with Second Chance never sets a best score.
    final newBest =
        !result.revived &&
        await ref
            .read(bestScoreControllerProvider.notifier)
            .record(result.score);
    await ref.read(playerStatsControllerProvider.notifier).record(result);
    final reward = await ref
        .read(runRewardsProvider)
        .forInfinity(
          result: result,
          infinityBest: ref.read(bestScoreControllerProvider),
          totalStars: ref.read(levelProgressControllerProvider).totalStars,
        );
    if (!mounted) return;
    setState(() {
      _newBest = newBest;
      _reward = reward;
    });
  }

  void _retry() => setState(() {
    _attempt++;
    _seed = _newSeed() + _attempt;
    _result = null;
    _newBest = false;
    _reward = Reward.none;
    _pendingFailure = null;
    _handle = GameViewHandle();
  });

  @override
  Widget build(BuildContext context) {
    final best = ref.watch(bestScoreControllerProvider);
    final result = _result;
    return Scaffold(
      body: NeonBackground(
        child: Stack(
          fit: StackFit.expand,
          children: [
            GameView(
              key: ValueKey(_attempt),
              rules: InfinityMode.rules,
              seed: _seed,
              bestScore: best,
              palette: paletteFor(
                ref.watch(equippedSkinProvider),
                NeonColors.blockCycle,
              ),
              handle: _handle,
              onFinished: _onRunEnded,
              onQuit: () => context.go(AppRoutes.home),
            ),
            if (_pendingFailure != null)
              SecondChancePanel(
                fairnessNote: context.l10n.secondChanceInfinityNote,
                used: _pendingFailure!.revives,
                maxUses:
                    _pendingFailure!.revives + _pendingFailure!.revivesLeft,
                onRevive: _revive,
                onDecline: _declineSecondChance,
                extraAction: RewardedSecondChanceButton(
                  runTicket: _chanceTicket,
                  onRevive: _revive,
                ),
              ),
            if (result != null) _resultPanel(context, result, best),
          ],
        ),
      ),
    );
  }

  Widget _resultPanel(BuildContext context, RunResult result, int best) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return ResultPanel(
      title: l10n.infinityRunOver,
      color: NeonColors.magenta,
      content: [
        Text(
          '${result.score}',
          style: theme.textTheme.displayLarge?.copyWith(
            color: NeonColors.cyan,
            shadows: NeonGlow.text(NeonColors.cyan),
          ),
        ),
        if (_newBest)
          Text(
            l10n.resultNewBest.toUpperCase(),
            style: theme.textTheme.labelLarge?.copyWith(color: NeonColors.coin),
          ),
        if (!_reward.isEmpty) ...[
          const SizedBox(height: NeonSpacing.md),
          RewardLine(coins: _reward.coins, gems: _reward.gems),
        ],
        const SizedBox(height: NeonSpacing.lg),
        ResultLine(label: l10n.resultHeight, value: '${result.height}'),
        ResultLine(label: l10n.resultPerfects, value: '${result.perfects}'),
        ResultLine(label: l10n.resultBestCombo, value: '${result.maxCombo}'),
        ResultLine(label: l10n.resultBest, value: '$best'),
      ],
      actions: [
        NeonButton(
          label: l10n.actionPlayAgain,
          icon: Icons.refresh_rounded,
          onPressed: () => _leaveResults(_retry),
        ),
        NeonButton(
          label: l10n.actionHome,
          icon: Icons.home_rounded,
          variant: NeonButtonVariant.secondary,
          color: NeonColors.violet,
          onPressed: () => _leaveResults(() => context.go(AppRoutes.home)),
        ),
      ],
    );
  }
}
