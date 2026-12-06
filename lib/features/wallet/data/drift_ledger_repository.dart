import 'package:drift/drift.dart';

import '../../../infrastructure/database/app_database.dart';
import '../domain/wallet.dart';

/// [LedgerRepository] on the local Drift database. Every write runs in one
/// SQLite transaction, so a check-then-insert can never interleave with
/// another write.
class DriftLedgerRepository implements LedgerRepository {
  DriftLedgerRepository(this._db);

  final AppDatabase _db;

  Selectable<Balance> _balanceQuery() => _db
      .customSelect(
        'SELECT COALESCE(SUM(coins_delta), 0) AS coins, '
        'COALESCE(SUM(gems_delta), 0) AS gems FROM ledger_entries',
        readsFrom: {_db.ledgerEntries},
      )
      .map(
        (row) =>
            Balance(coins: row.read<int>('coins'), gems: row.read<int>('gems')),
      );

  @override
  Future<Balance> balance() => _balanceQuery().getSingle();

  @override
  Stream<Balance> watchBalance() => _balanceQuery().watchSingle();

  @override
  Stream<List<LedgerEntry>> watchHistory({int limit = 100}) {
    final query = _db.select(_db.ledgerEntries)
      ..orderBy([
        (t) => OrderingTerm.desc(t.createdAt),
        (t) => OrderingTerm.desc(t.id),
      ])
      ..limit(limit);
    return query.watch().map((rows) => rows.map(_toEntry).toList());
  }

  @override
  Future<bool> contains(String entryId) async =>
      await (_db.select(
        _db.ledgerEntries,
      )..where((t) => t.id.equals(entryId))).getSingleOrNull() !=
      null;

  @override
  Future<bool> credit(LedgerEntry entry, {List<String> grantItems = const []}) {
    if (entry.coinsDelta < 0 || entry.gemsDelta < 0) {
      throw ArgumentError('a credit cannot be negative: $entry');
    }
    return _db.transaction(() async {
      if (await contains(entry.id)) return false;
      await _db.into(_db.ledgerEntries).insert(_toRow(entry));
      for (final item in grantItems) {
        await _db
            .into(_db.inventoryItems)
            .insert(
              InventoryItemsCompanion.insert(
                itemId: item,
                source: entry.id,
                acquiredAt: entry.createdAt,
              ),
              mode: InsertMode.insertOrIgnore,
            );
      }
      return true;
    });
  }

  @override
  Future<bool> debit(LedgerEntry entry, {String? grantItem}) {
    return _db.transaction(() async {
      // Ownership first: buying an owned item is an error, not a silent no-op.
      if (grantItem != null && (await ownedItems()).contains(grantItem)) {
        throw AlreadyOwned('$grantItem is already owned');
      }
      if (await contains(entry.id)) return false;
      final current = await balance();
      if (current.coins + entry.coinsDelta < 0 ||
          current.gems + entry.gemsDelta < 0) {
        throw InsufficientFunds('$current cannot pay $entry');
      }
      await _db.into(_db.ledgerEntries).insert(_toRow(entry));
      if (grantItem != null) {
        await _db
            .into(_db.inventoryItems)
            .insert(
              InventoryItemsCompanion.insert(
                itemId: grantItem,
                source: entry.id,
                acquiredAt: entry.createdAt,
              ),
            );
      }
      return true;
    });
  }

  @override
  Future<Set<String>> ownedItems() async =>
      (await _db.select(_db.inventoryItems).get()).map((r) => r.itemId).toSet();

  @override
  Stream<Set<String>> watchOwnedItems() => _db
      .select(_db.inventoryItems)
      .watch()
      .map((rows) => rows.map((r) => r.itemId).toSet());

  LedgerEntriesCompanion _toRow(LedgerEntry e) => LedgerEntriesCompanion.insert(
    id: e.id,
    kind: e.kind.name,
    coinsDelta: e.coinsDelta,
    gemsDelta: e.gemsDelta,
    sourceRef: e.sourceRef,
    createdAt: e.createdAt,
  );

  LedgerEntry _toEntry(LedgerRow r) => LedgerEntry(
    id: r.id,
    kind: LedgerKind.values.asNameMap()[r.kind] ?? LedgerKind.adjustment,
    coinsDelta: r.coinsDelta,
    gemsDelta: r.gemsDelta,
    sourceRef: r.sourceRef,
    createdAt: r.createdAt,
  );
}
