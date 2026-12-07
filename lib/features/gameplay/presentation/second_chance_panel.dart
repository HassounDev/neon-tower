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

/// Offered after a miss while the run still has Second Chances (up to 3 per
/// run): continue for Coins or Gems at the current progressive price (or,
/// through [extraAction], a rewarded ad), or see the result. Optional and
/// never needed to finish a level; the fairness limit of a continued run is
/// stated on the panel.
class SecondChancePanel extends ConsumerStatefulWidget {
  const SecondChancePanel({
    super.key,
    required this.fairnessNote,
    required this.onRevive,
    required this.onDecline,
    this.used = 0,
    this.maxUses = 3,
    this.extraAction,
  });

  /// Level: "1 star max"; Infinity: "no best score".
  final String fairnessNote;
  final VoidCallback onRevive;
  final VoidCallback onDecline;

  /// Second Chances already used in this run (sets the price).
  final int used;
  final int maxUses;

  /// Another way to continue (the rewarded-ad option, provided by the
  /// screen so gameplay stays independent of ads).
  final Widget? extraAction;

  /// This panel's text is ~13 % smaller than the other result panels (it has
  /// the most content: counter, two notes and four buttons).
  static const textScale = 0.87;

  @override
  ConsumerState<SecondChancePanel> createState() => _SecondChancePanelState();
}

class _SecondChancePanelState extends ConsumerState<SecondChancePanel> {
  bool _busy = false;

  /// Pays and revives; an unaffordable or failed payment changes nothing
  /// (the Second Chance is not consumed).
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
    final theme = Theme.of(context);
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

    final media = MediaQuery.of(context);
    return MediaQuery(
      data: media.copyWith(
        textScaler: TextScaler.linear(
          media.textScaler.scale(100) / 100 * SecondChancePanel.textScale,
        ),
      ),
      child: ResultPanel(
        title: l10n.secondChanceTitle,
        color: NeonColors.cyan,
        dense: true,
        content: [
          Text(
            l10n.secondChanceCounter(widget.used + 1, widget.maxUses),
            textAlign: TextAlign.center,
            style: theme.textTheme.labelLarge?.copyWith(
              color: NeonColors.magenta,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            l10n.secondChanceExplanation,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 4),
          Text(
            widget.fairnessNote,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: NeonColors.textSecondary,
            ),
          ),
        ],
        actions: [
          payButton(config.secondChanceCoinPriceAt(widget.used)),
          payButton(config.secondChanceGemPriceAt(widget.used)),
          ?widget.extraAction,
          NeonButton(
            label: l10n.secondChanceDecline,
            variant: NeonButtonVariant.secondary,
            color: NeonColors.violet,
            onPressed: _busy ? null : widget.onDecline,
          ),
        ],
      ),
    );
  }
}
