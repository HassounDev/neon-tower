import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/time/clock.dart';
import '../../../infrastructure/remote_config/remote_config_service.dart';
import '../../../infrastructure/store/store_gateway.dart';
import '../../purchases/presentation/purchases_providers.dart';
import '../domain/shop_catalog.dart';

final shopCatalogProvider = Provider<ShopCatalog>((ref) => ShopCatalog.bundled);

/// Remote Config parameter with the promotion windows. Visibility only (D4,
/// approved 2026-12-06): the server never refuses a valid paid transaction.
const promotionsParameter = 'shop_promotions';

final promotionsProvider = Provider<List<Promotion>>((ref) {
  ref.watch(remoteConfigRevisionProvider);
  return Promotion.parseList(
    ref.watch(remoteConfigServiceProvider).getString(promotionsParameter),
    ref.watch(shopCatalogProvider).productIds,
  );
});

/// App Store products with Apple's localized prices, by id. Empty when the
/// store is unavailable or the products do not exist in App Store Connect.
final storeProductsProvider = FutureProvider<Map<String, StoreProduct>>((
  ref,
) async {
  final store = ref.watch(storeGatewayProvider);
  try {
    if (!await store.isAvailable()) return const {};
    final products = await store.products(
      ref.watch(shopCatalogProvider).productIds,
    );
    return {for (final p in products) p.id: p};
  } on Object catch (e) {
    if (kDebugMode) debugPrint('Store products unavailable: $e');
    return const {};
  }
});

/// Packs to show right now.
final visiblePacksProvider = Provider<List<PackOffer>>((ref) {
  final purchased = ref.watch(purchasedProductsProvider).value ?? const {};
  return ref
      .watch(shopCatalogProvider)
      .visible(
        now: ref.watch(clockProvider)(),
        promotions: ref.watch(promotionsProvider),
        purchasedProducts: purchased,
      );
});
