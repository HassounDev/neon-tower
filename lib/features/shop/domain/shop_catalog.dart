import 'dart:convert';

/// What an App Store pack is, for display. Prices always come from the App
/// Store; what a purchase actually credits is decided by the server.
enum PackKind { coins, gems, bundle, promo }

class PackOffer {
  const PackOffer({
    required this.productId,
    required this.kind,
    this.coins = 0,
    this.gems = 0,
    this.items = const [],
    this.highlight = false,
    this.oncePerAccount = false,
  });

  final String productId;
  final PackKind kind;

  /// Display copy of the server grant (kept equal by a test).
  final int coins;
  final int gems;
  final List<String> items;

  /// "Best value" badge.
  final bool highlight;

  /// Hidden once bought (starter bundle).
  final bool oncePerAccount;
}

/// A time window in which a promotional product is shown.
class Promotion {
  const Promotion({
    required this.productId,
    required this.start,
    required this.end,
  });

  final String productId;
  final DateTime start;
  final DateTime end;

  bool isActive(DateTime now) => !now.isBefore(start) && now.isBefore(end);

  /// Parses the Remote Config `shop_promotions` list:
  /// `[{"productId": "...", "start": ISO-8601, "end": ISO-8601}]`.
  /// Invalid entries are skipped; invalid JSON gives no promotions.
  static List<Promotion> parseList(String raw, Set<String> knownProducts) {
    if (raw.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List<Object?>) return const [];
      return [
        for (final item in decoded)
          if (item case {
            'productId': final String productId,
            'start': final String start,
            'end': final String end,
          })
            if (knownProducts.contains(productId))
              if ((DateTime.tryParse(start), DateTime.tryParse(end)) case (
                final DateTime s?,
                final DateTime e?,
              ))
                if (s.isBefore(e))
                  Promotion(productId: productId, start: s, end: e),
      ];
    } on FormatException {
      return const [];
    }
  }
}

/// The packs on sale. Product ids follow docs/PHASE3_PLAN.md §6; they are
/// approved as final (D3, 2026-12-06). Prices are set in App Store Connect.
class ShopCatalog {
  const ShopCatalog(this.packs);

  final List<PackOffer> packs;

  static const prefix = 'com.allcomp.neontower';

  static const bundled = ShopCatalog([
    PackOffer(
      productId: '$prefix.bundle.starter',
      kind: PackKind.bundle,
      coins: 10000,
      gems: 60,
      items: ['skin.sunset'],
      highlight: true,
      oncePerAccount: true,
    ),
    PackOffer(
      productId: '$prefix.bundle.mega',
      kind: PackKind.bundle,
      coins: 60000,
      gems: 500,
    ),
    PackOffer(
      productId: '$prefix.promo.weekend',
      kind: PackKind.promo,
      coins: 20000,
      gems: 100,
    ),
    PackOffer(productId: '$prefix.gems.small', kind: PackKind.gems, gems: 50),
    PackOffer(productId: '$prefix.gems.medium', kind: PackKind.gems, gems: 150),
    PackOffer(
      productId: '$prefix.gems.large',
      kind: PackKind.gems,
      gems: 400,
      highlight: true,
    ),
    PackOffer(
      productId: '$prefix.coins.small',
      kind: PackKind.coins,
      coins: 5000,
    ),
    PackOffer(
      productId: '$prefix.coins.medium',
      kind: PackKind.coins,
      coins: 15000,
    ),
    PackOffer(
      productId: '$prefix.coins.large',
      kind: PackKind.coins,
      coins: 40000,
      highlight: true,
    ),
  ]);

  Set<String> get productIds => {for (final p in packs) p.productId};

  PackOffer? byId(String productId) {
    for (final pack in packs) {
      if (pack.productId == productId) return pack;
    }
    return null;
  }

  /// Packs to show now: promo products only inside an active promotion;
  /// once-per-account packs hidden after purchase.
  List<PackOffer> visible({
    required DateTime now,
    required List<Promotion> promotions,
    required Set<String> purchasedProducts,
  }) => [
    for (final pack in packs)
      if (pack.kind != PackKind.promo ||
          promotions.any(
            (p) => p.productId == pack.productId && p.isActive(now),
          ))
        if (!pack.oncePerAccount || !purchasedProducts.contains(pack.productId))
          pack,
  ];
}
