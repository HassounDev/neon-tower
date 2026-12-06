import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/l10n.dart';
import '../../../shared/theme/neon_colors.dart';
import '../../../shared/theme/neon_spacing.dart';
import '../../../shared/widgets/neon_background.dart';
import '../../../shared/widgets/neon_button.dart';
import '../domain/wallet.dart';
import 'wallet_providers.dart';
import 'wallet_widgets.dart';

/// Balances, Gems → Coins exchange and the transaction history.
class WalletScreen extends ConsumerWidget {
  const WalletScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final balance = ref.watch(balanceProvider).value ?? Balance.zero;
    final history = ref.watch(walletHistoryProvider).value ?? const [];

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: Text(l10n.walletTitle)),
      body: NeonBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(NeonSpacing.lg),
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  CurrencyAmount(
                    currency: Currency.coins,
                    amount: balance.coins,
                    iconSize: 28,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  CurrencyAmount(
                    currency: Currency.gems,
                    amount: balance.gems,
                    iconSize: 28,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                ],
              ),
              const SizedBox(height: NeonSpacing.xl),
              const ExchangeCard(),
              const SizedBox(height: NeonSpacing.xl),
              Text(
                l10n.walletHistory.toUpperCase(),
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: NeonSpacing.sm),
              if (history.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(NeonSpacing.lg),
                  child: Text(
                    l10n.walletEmptyHistory,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                )
              else
                for (final entry in history) _HistoryTile(entry: entry),
            ],
          ),
        ),
      ),
    );
  }
}

/// Gems → Coins, in steps of the configured size.
class ExchangeCard extends ConsumerStatefulWidget {
  const ExchangeCard({super.key});

  @override
  ConsumerState<ExchangeCard> createState() => _ExchangeCardState();
}

class _ExchangeCardState extends ConsumerState<ExchangeCard> {
  int _steps = 1;
  bool _busy = false;

  Future<void> _exchange(int gems) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final coins = await ref.read(walletServiceProvider).exchange(gems);
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.walletExchangeDone(gems, coins))),
      );
      if (mounted) setState(() => _steps = 1);
    } on WalletException {
      messenger.showSnackBar(SnackBar(content: Text(l10n.walletNotEnoughGems)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final config = ref.watch(economyConfigProvider);
    final balance = ref.watch(balanceProvider).value ?? Balance.zero;
    final step = config.exchangeStepGems;
    final maxSteps = balance.gems ~/ step;
    final steps = _steps.clamp(1, maxSteps < 1 ? 1 : maxSteps);
    final gems = steps * step;
    final coins = config.coinsForGems(gems);
    final canExchange = maxSteps >= 1 && !_busy;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: NeonColors.surface,
        borderRadius: BorderRadius.circular(NeonSpacing.radiusMd),
        border: Border.all(color: NeonColors.gem.withValues(alpha: 0.5)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(NeonSpacing.lg),
        child: Column(
          children: [
            Text(
              l10n.walletExchange,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: NeonSpacing.xs),
            Text(
              l10n.walletExchangeRate(step, config.coinsForGems(step)),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: NeonSpacing.md),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  tooltip: l10n.walletLess,
                  onPressed: canExchange && steps > 1
                      ? () => setState(() => _steps = steps - 1)
                      : null,
                  icon: const Icon(Icons.remove_circle_outline),
                ),
                CurrencyAmount(currency: Currency.gems, amount: gems),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: NeonSpacing.sm),
                  child: Icon(Icons.arrow_forward_rounded),
                ),
                CurrencyAmount(currency: Currency.coins, amount: coins),
                IconButton(
                  tooltip: l10n.walletMore,
                  onPressed: canExchange && steps < maxSteps
                      ? () => setState(() => _steps = steps + 1)
                      : null,
                  icon: const Icon(Icons.add_circle_outline),
                ),
              ],
            ),
            const SizedBox(height: NeonSpacing.sm),
            NeonButton(
              label: l10n.walletExchangeAction,
              icon: Icons.swap_horiz_rounded,
              color: NeonColors.gem,
              onPressed: canExchange ? () => _exchange(gems) : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({required this.entry});

  final LedgerEntry entry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final (icon, label) = switch (entry.kind) {
      LedgerKind.reward => (Icons.flag_rounded, l10n.ledgerReward),
      LedgerKind.daily => (Icons.calendar_today_rounded, l10n.ledgerDaily),
      LedgerKind.milestone => (
        Icons.emoji_events_rounded,
        l10n.ledgerMilestone,
      ),
      LedgerKind.purchase => (Icons.shopping_bag_rounded, l10n.ledgerPurchase),
      LedgerKind.spend => (Icons.storefront_rounded, l10n.ledgerSpend),
      LedgerKind.exchange => (Icons.swap_horiz_rounded, l10n.ledgerExchange),
      LedgerKind.refund => (Icons.undo_rounded, l10n.ledgerRefund),
      LedgerKind.adjustment => (Icons.tune_rounded, l10n.ledgerAdjustment),
    };
    final date = DateFormat.yMMMd(
      Localizations.localeOf(context).toLanguageTag(),
    ).add_Hm().format(entry.createdAt);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon),
      title: Text(label),
      subtitle: Text(date),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (entry.coinsDelta != 0)
            CurrencyAmount(
              currency: Currency.coins,
              amount: entry.coinsDelta,
              signed: true,
              iconSize: 14,
              style: Theme.of(context).textTheme.labelMedium,
            ),
          if (entry.gemsDelta != 0)
            CurrencyAmount(
              currency: Currency.gems,
              amount: entry.gemsDelta,
              signed: true,
              iconSize: 14,
              style: Theme.of(context).textTheme.labelMedium,
            ),
        ],
      ),
    );
  }
}
