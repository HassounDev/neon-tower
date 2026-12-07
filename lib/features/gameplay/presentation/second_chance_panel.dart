import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/l10n/number_format.dart';
import '../../../shared/theme/neon_colors.dart';
import '../../../shared/widgets/neon_button.dart';
import '../../../shared/widgets/result_panel.dart';
import '../../wallet/domain/wallet.dart';
import '../../wallet/presentation/wallet_providers.dart';
import '../../wallet/presentation/wallet_widgets.dart';

/// Offered once after a miss: continue for Coins or Gems (or, through
/// [extraAction], a rewarded ad), or see the result. Optional and never
/// needed to finish a level; the fairness limit of a continued run is stated
/// on the panel.
class SecondChancePanel extends ConsumerStatefulWidget {
  const SecondChancePanel({
    super.key,
    required this.fairnessNote,
    required this.onRevive,
    required this.onDecline,
    this.extraAction,
  });

  /// Level: "1 star max"; Infinity: "no best score".
  final String fairnessNote;
  final VoidCallback onRevive;
  final VoidCallback onDecline;

  /// Another way to continue (the rewarded-ad option, provided by the
  /// screen so gameplay stays independent of ads).
  final Widget? extraAction;

  @override
  ConsumerState<SecondChancePanel> createState() => _SecondChancePanelState();
}

class _SecondChancePanelState extends ConsumerState<SecondChancePanel> {
  bool _busy = false;

  Future<void> _pay(Price price) async {
    setState(() => _busy = true);
    try {
      await ref.read(walletServiceProvider).pay(price, 'second-chance');
      widget.onRevive();
    } on InsufficientFunds {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final config = ref.watch(economyConfigProvider);
    final balance = ref.watch(balanceProvider).value ?? Balance.zero;
    Widget payButton(Price price) => NeonButton(
      label: l10n.secondChancePay(
        context.amount(price.amount),
        price.currency.label(l10n),
      ),
      icon: price.currency.icon,
      color: price.currency.color,
      onPressed: !_busy && balance.covers(price) ? () => _pay(price) : null,
    );

    return ResultPanel(
      title: l10n.secondChanceTitle,
      color: NeonColors.cyan,
      content: [
        Text(
          l10n.secondChanceExplanation,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 6),
        Text(
          widget.fairnessNote,
          textAlign: TextAlign.center,
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: NeonColors.textSecondary),
        ),
      ],
      actions: [
        payButton(config.secondChanceCoinPrice),
        payButton(config.secondChanceGemPrice),
        ?widget.extraAction,
        NeonButton(
          label: l10n.secondChanceDecline,
          variant: NeonButtonVariant.secondary,
          color: NeonColors.violet,
          onPressed: _busy ? null : widget.onDecline,
        ),
      ],
    );
  }
}
