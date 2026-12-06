import '../../wallet/domain/wallet.dart';

/// A tower skin: block colours for every mode. Purely cosmetic.
class Skin {
  const Skin({required this.id, this.price, this.premium = false});

  /// Inventory item id, `skin.<name>`. Never rename (owned items refer to it).
  final String id;

  /// Null for the free default skin.
  final Price? price;
  final bool premium;

  bool get isFree => price == null;
}

/// The skin catalog (docs/PHASE3_PLAN.md §5, approved: standard 2,000–8,000
/// Coins, premium 60–150 Gems).
abstract final class Skins {
  static const neon = Skin(id: 'skin.neon');

  static const all = [
    neon,
    Skin(id: 'skin.sunset', price: Price.coins(2000)),
    Skin(id: 'skin.ice', price: Price.coins(3000)),
    Skin(id: 'skin.toxic', price: Price.coins(4500)),
    Skin(id: 'skin.gold', price: Price.coins(8000)),
    Skin(id: 'skin.prism', price: Price.gems(60), premium: true),
    Skin(id: 'skin.aurora', price: Price.gems(100), premium: true),
    Skin(id: 'skin.void', price: Price.gems(150), premium: true),
  ];

  static Skin? byId(String id) {
    for (final skin in all) {
      if (skin.id == id) return skin;
    }
    return null;
  }

  /// Owned = bought, granted by a bundle, or free.
  static bool isOwned(Skin skin, Set<String> ownedItems) =>
      skin.isFree || ownedItems.contains(skin.id);
}

/// The equipped skin id. Implemented in the data layer.
abstract interface class EquippedSkinRepository {
  String load();
  Future<void> save(String skinId);
}
