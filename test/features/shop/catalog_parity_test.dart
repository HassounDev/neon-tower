import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:neon_tower/features/shop/domain/shop_catalog.dart';

/// The shop's display copy must match what the server actually credits
/// (functions/src/catalog.json): same products, same amounts, same items.
void main() {
  test('app catalog matches the server grant table', () {
    final server =
        jsonDecode(File('functions/src/catalog.json').readAsStringSync())
            as Map<String, Object?>;
    expect(server['bundleId'], ShopCatalog.prefix);
    final products = server['products']! as Map<String, Object?>;
    expect(products.keys.toSet(), ShopCatalog.bundled.productIds);
    for (final pack in ShopCatalog.bundled.packs) {
      final grant = products[pack.productId]! as Map<String, Object?>;
      expect(grant['coins'], pack.coins, reason: pack.productId);
      expect(grant['gems'], pack.gems, reason: pack.productId);
      expect(grant['items'], pack.items, reason: pack.productId);
    }
  });
}
