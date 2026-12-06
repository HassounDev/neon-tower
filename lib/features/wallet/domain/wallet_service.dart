import 'economy_config.dart';
import 'wallet.dart';

/// The only way the app changes balances: every operation becomes one
/// atomic ledger line.
class WalletService {
  WalletService({
    required LedgerRepository ledger,
    required EconomyConfig config,
    required DateTime Function() now,
    required String Function() newId,
  }) : _ledger = ledger,
       _config = config,
       _now = now,
       _newId = newId;

  final LedgerRepository _ledger;
  final EconomyConfig _config;
  final DateTime Function() _now;
  final String Function() _newId;

  /// Credits [reward] once under [id]. Returns false when already credited
  /// or when the reward is empty.
  Future<bool> grant({
    required String id,
    required LedgerKind kind,
    required Reward reward,
    required String sourceRef,
    List<String> items = const [],
  }) {
    if (reward.isEmpty && items.isEmpty) return Future.value(false);
    return _ledger.credit(
      LedgerEntry(
        id: id,
        kind: kind,
        coinsDelta: reward.coins,
        gemsDelta: reward.gems,
        sourceRef: sourceRef,
        createdAt: _now(),
      ),
      grantItems: items,
    );
  }

  /// Exchanges [gems] for Coins at the configured rate. Throws
  /// [InvalidExchange] or [InsufficientFunds].
  Future<int> exchange(int gems) async {
    final coins = _config.coinsForGems(gems);
    await _ledger.debit(
      LedgerEntry(
        id: 'exchange:${_newId()}',
        kind: LedgerKind.exchange,
        coinsDelta: coins,
        gemsDelta: -gems,
        sourceRef: '${gems}g->${coins}c',
        createdAt: _now(),
      ),
    );
    return coins;
  }

  /// Buys an owned-forever item. Throws [InsufficientFunds] or
  /// [AlreadyOwned].
  Future<void> buyItem(String itemId, Price price) async {
    await _ledger.debit(
      _debit(LedgerIds.item(itemId), price, itemId),
      grantItem: itemId,
    );
  }

  /// Pays for a consumable action (Second Chance). Throws
  /// [InsufficientFunds].
  Future<void> pay(Price price, String sourceRef) async {
    await _ledger.debit(_debit('spend:${_newId()}', price, sourceRef));
  }

  LedgerEntry _debit(String id, Price price, String sourceRef) => LedgerEntry(
    id: id,
    kind: LedgerKind.spend,
    coinsDelta: price.currency == Currency.coins ? -price.amount : 0,
    gemsDelta: price.currency == Currency.gems ? -price.amount : 0,
    sourceRef: sourceRef,
    createdAt: _now(),
  );
}
