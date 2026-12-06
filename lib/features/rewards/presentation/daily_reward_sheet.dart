import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../shared/theme/neon_colors.dart';
import '../../../shared/theme/neon_glow.dart';
import '../../../shared/theme/neon_spacing.dart';
import '../../../shared/widgets/neon_button.dart';
import '../../wallet/domain/wallet.dart';
import '../../wallet/presentation/wallet_providers.dart';
import '../../wallet/presentation/wallet_widgets.dart';
import 'rewards_providers.dart';

/// Gift button for the home screen; glows when today's reward is waiting.
class DailyRewardButton extends ConsumerWidget {
  const DailyRewardButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final available = ref.watch(dailyRewardStatusProvider).available;
    final l10n = context.l10n;
    return IconButton(
      tooltip: available ? l10n.dailyAvailable : l10n.dailyTitle,
      onPressed: () => showDailyRewardSheet(context),
      icon: Badge(
        isLabelVisible: available,
        backgroundColor: NeonColors.magenta,
        child: Icon(
          Icons.card_giftcard_rounded,
          color: available ? NeonColors.coin : null,
          shadows: available ? NeonGlow.text(NeonColors.coin) : null,
        ),
      ),
    );
  }
}

Future<void> showDailyRewardSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: NeonColors.surface,
      showDragHandle: true,
      builder: (_) => const DailyRewardSheet(),
    );

class DailyRewardSheet extends ConsumerStatefulWidget {
  const DailyRewardSheet({super.key});

  @override
  ConsumerState<DailyRewardSheet> createState() => _DailyRewardSheetState();
}

class _DailyRewardSheetState extends ConsumerState<DailyRewardSheet> {
  bool _busy = false;

  Future<void> _claim() async {
    setState(() => _busy = true);
    final reward = await ref
        .read(dailyRewardControllerProvider.notifier)
        .claim();
    if (!mounted) return;
    setState(() => _busy = false);
    if (reward != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: RewardLine(coins: reward.coins, gems: reward.gems),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final status = ref.watch(dailyRewardStatusProvider);
    final rewards = ref.watch(economyConfigProvider).dailyRewards;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          NeonSpacing.lg,
          0,
          NeonSpacing.lg,
          NeonSpacing.xl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.dailyTitle.toUpperCase(),
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: NeonColors.coin,
                shadows: NeonGlow.text(NeonColors.coin, intensity: 0.5),
              ),
            ),
            const SizedBox(height: NeonSpacing.xs),
            Text(
              l10n.dailyExplanation,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: NeonSpacing.lg),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: NeonSpacing.sm,
              runSpacing: NeonSpacing.sm,
              children: [
                for (var i = 0; i < rewards.length; i++)
                  _DayTile(
                    day: i + 1,
                    coins: rewards[i].coins,
                    gems: rewards[i].gems,
                    claimed:
                        i < status.dayIndex ||
                        (i == status.dayIndex && !status.available),
                    today: i == status.dayIndex,
                  ),
              ],
            ),
            const SizedBox(height: NeonSpacing.xl),
            NeonButton(
              label: status.available ? l10n.dailyClaim : l10n.dailyComeBack,
              icon: status.available
                  ? Icons.card_giftcard_rounded
                  : Icons.schedule_rounded,
              color: NeonColors.coin,
              onPressed: status.available && !_busy ? _claim : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _DayTile extends StatelessWidget {
  const _DayTile({
    required this.day,
    required this.coins,
    required this.gems,
    required this.claimed,
    required this.today,
  });

  final int day;
  final int coins;
  final int gems;
  final bool claimed;
  final bool today;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final currency = gems > 0 ? Currency.gems : Currency.coins;
    final color = today ? currency.color : NeonColors.textSecondary;
    return Container(
      width: 72,
      padding: const EdgeInsets.all(NeonSpacing.sm),
      decoration: BoxDecoration(
        color: NeonColors.surfaceRaised,
        borderRadius: BorderRadius.circular(NeonSpacing.radiusSm),
        border: Border.all(color: color, width: today ? 2 : 1),
      ),
      child: Column(
        children: [
          Text(
            l10n.dailyDay(day),
            style: Theme.of(context).textTheme.labelMedium,
          ),
          const SizedBox(height: NeonSpacing.xs),
          if (claimed)
            const Icon(Icons.check_circle_rounded, color: NeonColors.lime)
          else
            Icon(currency.icon, color: currency.color),
          const SizedBox(height: NeonSpacing.xs),
          FittedBox(
            child: Text(
              '${gems > 0 ? gems : coins}',
              style: Theme.of(context).textTheme.labelMedium,
            ),
          ),
        ],
      ),
    );
  }
}
