import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/l10n/number_format.dart';
import '../../../shared/theme/neon_colors.dart';
import '../../../shared/theme/neon_glow.dart';
import '../../../shared/theme/neon_spacing.dart';
import '../../wallet/domain/wallet.dart';
import '../../wallet/presentation/wallet_providers.dart';
import '../../wallet/presentation/wallet_widgets.dart';
import '../domain/skins.dart';
import 'inventory_providers.dart';

String skinName(AppLocalizations l10n, String id) => switch (id) {
  'skin.sunset' => l10n.skinSunset,
  'skin.ice' => l10n.skinIce,
  'skin.toxic' => l10n.skinToxic,
  'skin.gold' => l10n.skinGold,
  'skin.prism' => l10n.skinPrism,
  'skin.aurora' => l10n.skinAurora,
  'skin.void' => l10n.skinVoid,
  _ => l10n.skinNeon,
};

/// All skins: buy with Coins / Gems, equip the owned ones.
class SkinGrid extends ConsumerWidget {
  const SkinGrid({super.key});

  Future<void> _buy(BuildContext context, WidgetRef ref, Skin skin) async {
    final l10n = context.l10n;
    final price = skin.price!;
    final messenger = ScaffoldMessenger.of(context);
    final currency = price.currency.label(l10n);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: NeonColors.surface,
        title: Text(skinName(l10n, skin.id)),
        content: Text(
          l10n.shopConfirmBuy(context.amount(price.amount), currency),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.actionCancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.shopBuy),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(walletServiceProvider).buyItem(skin.id, price);
      await ref.read(equippedSkinProvider.notifier).equip(skin.id);
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.shopBought(skinName(l10n, skin.id)))),
      );
    } on InsufficientFunds {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.walletNotEnough(currency))),
      );
    } on AlreadyOwned {
      // Bought meanwhile (another tap): nothing to do.
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final owned = ref.watch(ownedItemsProvider).value ?? const <String>{};
    final equipped = ref.watch(equippedSkinProvider);
    final balance = ref.watch(balanceProvider).value ?? Balance.zero;
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: NeonSpacing.md,
      crossAxisSpacing: NeonSpacing.md,
      childAspectRatio: 0.82,
      children: [
        for (final skin in Skins.all)
          _SkinCard(
            skin: skin,
            owned: Skins.isOwned(skin, owned),
            equipped: equipped == skin.id,
            affordable: skin.price == null || balance.covers(skin.price!),
            onEquip: () =>
                ref.read(equippedSkinProvider.notifier).equip(skin.id),
            onBuy: () => _buy(context, ref, skin),
          ),
      ],
    );
  }
}

class _SkinCard extends StatelessWidget {
  const _SkinCard({
    required this.skin,
    required this.owned,
    required this.equipped,
    required this.affordable,
    required this.onEquip,
    required this.onBuy,
  });

  final Skin skin;
  final bool owned;
  final bool equipped;
  final bool affordable;
  final VoidCallback onEquip;
  final VoidCallback onBuy;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = skinPalettes[skin.id] ?? neonPreview;
    final accent = skin.premium ? NeonColors.gem : NeonColors.violet;
    final name = skinName(l10n, skin.id);
    return Semantics(
      label: name,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: NeonColors.surface,
          borderRadius: BorderRadius.circular(NeonSpacing.radiusMd),
          border: Border.all(
            color: equipped ? NeonColors.cyan : accent.withValues(alpha: 0.5),
            width: equipped ? 2.5 : 1.5,
          ),
          boxShadow: equipped
              ? NeonGlow.box(NeonColors.cyan, intensity: 0.4)
              : null,
        ),
        child: Padding(
          padding: const EdgeInsets.all(NeonSpacing.md),
          child: Column(
            children: [
              Expanded(child: _TowerPreview(palette: palette)),
              const SizedBox(height: NeonSpacing.sm),
              Text(name, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: NeonSpacing.sm),
              SizedBox(
                width: double.infinity,
                child: equipped
                    ? OutlinedButton(
                        onPressed: null,
                        child: Text(l10n.lockerEquipped),
                      )
                    : owned
                    ? OutlinedButton(
                        onPressed: onEquip,
                        child: Text(l10n.lockerEquip),
                      )
                    : FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: skin.price!.currency.color,
                          foregroundColor: NeonColors.background,
                        ),
                        onPressed: affordable ? onBuy : null,
                        child: FittedBox(
                          child: CurrencyAmount(
                            currency: skin.price!.currency,
                            amount: skin.price!.amount,
                            style: Theme.of(context).textTheme.labelLarge
                                ?.copyWith(color: NeonColors.background),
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

/// Four stacked blocks in the skin's colours.
class _TowerPreview extends StatelessWidget {
  const _TowerPreview({required this.palette});

  final List<Color> palette;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        for (var i = 3; i >= 0; i--)
          Container(
            width: 70 - i * 6.0,
            height: 12,
            margin: const EdgeInsets.only(top: 2),
            decoration: BoxDecoration(
              color: palette[i % palette.length],
              borderRadius: BorderRadius.circular(2),
              boxShadow: NeonGlow.box(
                palette[i % palette.length],
                intensity: 0.25,
              ),
            ),
          ),
      ],
    );
  }
}
