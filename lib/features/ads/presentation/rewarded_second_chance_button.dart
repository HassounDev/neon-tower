import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../shared/theme/neon_colors.dart';
import '../../../shared/widgets/neon_button.dart';
import 'ads_providers.dart';

/// The rewarded option of the Second Chance panel (AD3): revives only when
/// the SDK confirmed the reward, once per run. Hidden when ads cannot run
/// (production before approval, remote switch, no consent); disabled while
/// no ad is ready. The other options never depend on it.
class RewardedSecondChanceButton extends ConsumerStatefulWidget {
  const RewardedSecondChanceButton({
    super.key,
    required this.runTicket,
    required this.onRevive,
  });

  /// Any object unique to the current run (e.g. the run's game handle).
  final Object runTicket;
  final VoidCallback onRevive;

  @override
  ConsumerState<RewardedSecondChanceButton> createState() =>
      _RewardedSecondChanceButtonState();
}

class _RewardedSecondChanceButtonState
    extends ConsumerState<RewardedSecondChanceButton> {
  bool _busy = false;
  bool _notFinished = false;

  Future<void> _watch() async {
    setState(() {
      _busy = true;
      _notFinished = false;
    });
    final outcome = await ref
        .read(adsControllerProvider.notifier)
        .showRewardedSecondChance(widget.runTicket);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _notFinished = outcome == RewardedOutcome.notEarned;
    });
    if (outcome == RewardedOutcome.earned) widget.onRevive();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final status = ref.watch(adsControllerProvider);
    if (!ref.read(adsControllerProvider.notifier).rewardedOffered) {
      return const SizedBox.shrink();
    }
    final ready = status.rewarded.state == AdSlotState.ready;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        NeonButton(
          label: ready ? l10n.adsWatchToContinue : l10n.adsUnavailable,
          icon: Icons.smart_display_rounded,
          color: NeonColors.magenta,
          variant: NeonButtonVariant.secondary,
          onPressed: ready && !_busy ? _watch : null,
        ),
        if (_notFinished)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              l10n.adsNotFinished,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
      ],
    );
  }
}
