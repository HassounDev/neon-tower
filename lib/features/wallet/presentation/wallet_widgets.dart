import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/l10n/number_format.dart';
import '../../../shared/theme/neon_colors.dart';
import '../../../shared/theme/neon_spacing.dart';
import '../domain/wallet.dart';
import 'wallet_providers.dart';

extension CurrencyUi on Currency {
  Color get color => switch (this) {
    Currency.coins => NeonColors.coin,
    Currency.gems => NeonColors.gem,
  };

  IconData get icon => switch (this) {
    Currency.coins => Icons.monetization_on_rounded,
    Currency.gems => Icons.diamond_rounded,
  };

  String label(AppLocalizations l10n) => switch (this) {
    Currency.coins => l10n.walletCoins,
    Currency.gems => l10n.walletGems,
  };
}

/// Icon + amount in the currency's colour.
class CurrencyAmount extends StatelessWidget {
  const CurrencyAmount({
    super.key,
    required this.currency,
    required this.amount,
    this.signed = false,
    this.style,
    this.iconSize = 18,
  });

  final Currency currency;
  final int amount;
  final bool signed;
  final TextStyle? style;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final text = signed ? context.signedAmount(amount) : context.amount(amount);
    return Semantics(
      label: '$text ${currency.label(context.l10n)}',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(currency.icon, size: iconSize, color: currency.color),
          const SizedBox(width: NeonSpacing.xs),
          Text(
            text,
            style: (style ?? Theme.of(context).textTheme.titleMedium)?.copyWith(
              color: currency.color,
            ),
          ),
        ],
      ),
    );
  }
}

/// Coins and Gems balance; tapping opens the wallet.
class WalletBar extends ConsumerWidget {
  const WalletBar({super.key, this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balance = ref.watch(balanceProvider).value ?? Balance.zero;
    return Semantics(
      button: onTap != null,
      label: context.l10n.walletTitle,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(NeonSpacing.radiusSm),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: NeonSpacing.sm,
            vertical: NeonSpacing.xs,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CurrencyAmount(currency: Currency.coins, amount: balance.coins),
              const SizedBox(width: NeonSpacing.md),
              CurrencyAmount(currency: Currency.gems, amount: balance.gems),
            ],
          ),
        ),
      ),
    );
  }
}

/// "+50 coins · +2 gems" line (result panels, reward toasts).
class RewardLine extends StatelessWidget {
  const RewardLine({super.key, required this.coins, required this.gems});

  final int coins;
  final int gems;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: NeonSpacing.lg,
      children: [
        if (coins > 0)
          CurrencyAmount(currency: Currency.coins, amount: coins, signed: true),
        if (gems > 0)
          CurrencyAmount(currency: Currency.gems, amount: gems, signed: true),
      ],
    );
  }
}
