/// Coins and Gems: balances, ledger entries and the rules every change obeys.
/// Pure Dart; shared by rewards, shop, purchases and inventory.
library;

enum Currency { coins, gems }

class Balance {
  const Balance({required this.coins, required this.gems});

  static const zero = Balance(coins: 0, gems: 0);

  final int coins;
  final int gems;

  int of(Currency currency) => switch (currency) {
    Currency.coins => coins,
    Currency.gems => gems,
  };

  bool covers(Price price) => of(price.currency) >= price.amount;

  @override
  bool operator ==(Object other) =>
      other is Balance && other.coins == coins && other.gems == gems;

  @override
  int get hashCode => Object.hash(coins, gems);

  @override
  String toString() => 'Balance($coins coins, $gems gems)';
}

/// An in-game price.
class Price {
  const Price.coins(this.amount) : currency = Currency.coins;
  const Price.gems(this.amount) : currency = Currency.gems;

  final Currency currency;
  final int amount;

  @override
  bool operator ==(Object other) =>
      other is Price && other.currency == currency && other.amount == amount;

  @override
  int get hashCode => Object.hash(currency, amount);
}

/// Why a ledger line exists (history icons, audits).
enum LedgerKind {
  reward,
  daily,
  milestone,
  purchase,
  spend,
  exchange,
  refund,
  adjustment,
}

/// One immutable line of the wallet history. Balances are the sum of all
/// lines, so they can never disagree with the history.
class LedgerEntry {
  const LedgerEntry({
    required this.id,
    required this.kind,
    this.coinsDelta = 0,
    this.gemsDelta = 0,
    required this.sourceRef,
    required this.createdAt,
  });

  /// Unique. Things that may only happen once use a deterministic id (see
  /// [LedgerIds]): inserting an existing id is a no-op, so retries and
  /// duplicates can never pay twice.
  final String id;
  final LedgerKind kind;
  final int coinsDelta;
  final int gemsDelta;

  /// What caused it: level id, product id, transaction id, item id…
  final String sourceRef;
  final DateTime createdAt;

  bool get isDebit => coinsDelta < 0 || gemsDelta < 0;

  @override
  bool operator ==(Object other) =>
      other is LedgerEntry &&
      other.id == id &&
      other.kind == kind &&
      other.coinsDelta == coinsDelta &&
      other.gemsDelta == gemsDelta &&
      other.sourceRef == sourceRef &&
      other.createdAt == createdAt;

  @override
  int get hashCode =>
      Object.hash(id, kind, coinsDelta, gemsDelta, sourceRef, createdAt);

  @override
  String toString() => 'LedgerEntry($id, $kind, $coinsDelta c, $gemsDelta g)';
}

/// Deterministic ids for one-time credits.
abstract final class LedgerIds {
  static String levelFirstClear(String levelId) => 'level:$levelId:first';
  static String levelStar(String levelId, int star) =>
      'level:$levelId:star$star';
  static String levelThreeStars(String levelId) => 'level:$levelId:3stars';
  static String milestone(String milestoneId) => 'milestone:$milestoneId';
  static String daily(String isoDate) => 'daily:$isoDate';
  static String purchase(String transactionId) => 'purchase:$transactionId';
  static String item(String itemId) => 'item:$itemId';
}

sealed class WalletException implements Exception {
  const WalletException(this.message);

  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

final class InsufficientFunds extends WalletException {
  const InsufficientFunds(super.message);
}

final class InvalidExchange extends WalletException {
  const InvalidExchange(super.message);
}

final class AlreadyOwned extends WalletException {
  const AlreadyOwned(super.message);
}

/// Persistence of the ledger and owned items. Implementations must apply
/// every write atomically.
abstract interface class LedgerRepository {
  Future<Balance> balance();
  Stream<Balance> watchBalance();

  /// Newest first.
  Stream<List<LedgerEntry>> watchHistory({int limit = 100});

  Future<bool> contains(String entryId);

  /// Inserts a credit (no negative delta allowed). Returns false — and
  /// changes nothing — if an entry with the same id already exists.
  Future<bool> credit(LedgerEntry entry, {List<String> grantItems = const []});

  /// Inserts a debit (or an exchange) atomically: throws [InsufficientFunds]
  /// if the resulting balance of either currency would be negative, and
  /// [AlreadyOwned] if [grantItem] is owned. Duplicate ids are no-ops
  /// returning false.
  Future<bool> debit(LedgerEntry entry, {String? grantItem});

  Future<Set<String>> ownedItems();
  Stream<Set<String>> watchOwnedItems();
}
