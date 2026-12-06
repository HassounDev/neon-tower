import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/l10n/number_format.dart';
import '../../../infrastructure/store/store_gateway.dart';
import '../../../shared/theme/neon_colors.dart';
import '../../../shared/theme/neon_glow.dart';
import '../../../shared/theme/neon_spacing.dart';
import '../../../shared/widgets/neon_background.dart';
import '../../inventory/presentation/skin_grid.dart';
import '../../purchases/presentation/purchases_providers.dart';
import '../../wallet/presentation/wallet_screen.dart';
import '../../wallet/presentation/wallet_widgets.dart';
import '../domain/shop_catalog.dart';
import 'shop_providers.dart';

/// Packs (App Store), skins (Coins / Gems) and the Gems exchange.
class ShopScreen extends ConsumerWidget {
  const ShopScreen({super.key});

  void _announce(BuildContext context, PurchaseEvent event) {
    final l10n = context.l10n;
    final text = switch (event) {
      PurchaseCompleted(:final coins, :final gems) => l10n.shopPurchaseCredited(
        context.amount(coins),
        context.amount(gems),
      ),
      PurchasePending() => l10n.shopPurchasePending,
      PurchaseAwaitingVerification() => l10n.shopPurchaseAwaiting,
      PurchaseCanceled() => null,
      PurchaseFailed() => l10n.shopPurchaseFailed,
    };
    if (text == null) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    ref.listen(purchasesControllerProvider.select((s) => s.lastEvent), (
      _,
      event,
    ) {
      if (event != null) _announce(context, event);
    });
    final packs = ref.watch(visiblePacksProvider);
    final products = ref.watch(storeProductsProvider).value ?? const {};
    final canPurchase = ref.watch(purchaseCoordinatorProvider).canPurchase;
    final busy = ref.watch(purchasesControllerProvider).busyProduct;

    List<Widget> section(String title, Iterable<PackOffer> items) => [
      if (items.isNotEmpty) ...[
        _SectionTitle(title),
        for (final pack in items)
          _PackCard(
            pack: pack,
            product: canPurchase ? products[pack.productId] : null,
            busy: busy == pack.productId,
            onBuy: () => ref
                .read(purchasesControllerProvider.notifier)
                .buy(pack.productId),
          ),
      ],
    ];

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(l10n.homeShop),
        actions: [WalletBar(onTap: () => context.go(AppRoutes.wallet))],
      ),
      body: NeonBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(NeonSpacing.lg),
            children: [
              if (!canPurchase) _Notice(text: l10n.shopStoreUnavailable),
              ...section(
                l10n.shopOffers,
                packs.where(
                  (p) => p.kind == PackKind.bundle || p.kind == PackKind.promo,
                ),
              ),
              ...section(
                l10n.walletGems,
                packs.where((p) => p.kind == PackKind.gems),
              ),
              ...section(
                l10n.walletCoins,
                packs.where((p) => p.kind == PackKind.coins),
              ),
              _SectionTitle(l10n.shopSkins),
              const SkinGrid(),
              const SizedBox(height: NeonSpacing.xl),
              const ExchangeCard(),
              const SizedBox(height: NeonSpacing.lg),
              Text(
                l10n.shopAccountNotice,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: NeonSpacing.lg, bottom: NeonSpacing.sm),
    child: Text(
      text.toUpperCase(),
      style: Theme.of(context).textTheme.labelLarge,
    ),
  );
}

class _Notice extends StatelessWidget {
  const _Notice({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(NeonSpacing.md),
    decoration: BoxDecoration(
      color: NeonColors.surfaceRaised,
      borderRadius: BorderRadius.circular(NeonSpacing.radiusSm),
    ),
    child: Row(
      children: [
        const Icon(Icons.info_outline_rounded, color: NeonColors.textSecondary),
        const SizedBox(width: NeonSpacing.sm),
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
        ),
      ],
    ),
  );
}

class _PackCard extends StatelessWidget {
  const _PackCard({
    required this.pack,
    required this.product,
    required this.busy,
    required this.onBuy,
  });

  final PackOffer pack;

  /// Null when the pack cannot be bought now (no store / not configured).
  final StoreProduct? product;
  final bool busy;
  final VoidCallback onBuy;

  String _title(AppLocalizations l10n, BuildContext context) =>
      switch (pack.kind) {
        PackKind.coins => l10n.shopPackCoins(context.amount(pack.coins)),
        PackKind.gems => l10n.shopPackGems(context.amount(pack.gems)),
        PackKind.bundle when pack.oncePerAccount => l10n.shopStarterBundle,
        PackKind.bundle => l10n.shopMegaBundle,
        PackKind.promo => l10n.shopPromo,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final accent = switch (pack.kind) {
      PackKind.coins => NeonColors.coin,
      PackKind.gems => NeonColors.gem,
      PackKind.bundle || PackKind.promo => NeonColors.magenta,
    };
    final product = this.product;
    return Padding(
      padding: const EdgeInsets.only(bottom: NeonSpacing.md),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: NeonColors.surface,
          borderRadius: BorderRadius.circular(NeonSpacing.radiusMd),
          border: Border.all(
            color: accent.withValues(alpha: pack.highlight ? 1 : 0.5),
            width: pack.highlight ? 2 : 1,
          ),
          boxShadow: pack.highlight
              ? NeonGlow.box(accent, intensity: 0.3)
              : null,
        ),
        child: Padding(
          padding: const EdgeInsets.all(NeonSpacing.md),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            _title(l10n, context),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        if (pack.highlight) ...[
                          const SizedBox(width: NeonSpacing.sm),
                          Text(
                            l10n.shopBestValue.toUpperCase(),
                            style: Theme.of(
                              context,
                            ).textTheme.labelMedium?.copyWith(color: accent),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: NeonSpacing.xs),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: RewardLine(coins: pack.coins, gems: pack.gems),
                    ),
                    for (final item in pack.items)
                      Text(
                        l10n.shopIncludesSkin(skinName(l10n, item)),
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                  ],
                ),
              ),
              const SizedBox(width: NeonSpacing.md),
              SizedBox(
                width: 104,
                child: busy
                    ? const Center(child: CircularProgressIndicator())
                    : FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: NeonColors.background,
                        ),
                        onPressed: product == null ? null : onBuy,
                        child: FittedBox(
                          child: Text(product?.price ?? l10n.shopUnavailable),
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
