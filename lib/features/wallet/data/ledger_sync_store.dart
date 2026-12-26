import 'package:drift/drift.dart';

import '../../../infrastructure/backend/ledger_sync_api.dart';
import '../../../infrastructure/database/app_database.dart';
import '../domain/wallet.dart';

/// The local side of wallet sync: lines not yet on the server (outbox) and
/// how far this device has read the account's ledger.
class LedgerSyncStore {
  LedgerSyncStore(this._db);

  final AppDatabase _db;

  /// Purchases and refunds are written by the server, never sent to it.
  Expression<bool> _pending($LedgerEntriesTable t) =>
      t.syncedAt.isNull() &
      t.kind.isNotIn([LedgerKind.purchase.name, LedgerKind.refund.name]);

  Stream<int> watchPendingCount() => _pendingCount().watchSingle().distinct();

  Future<int> pendingCount() => _pendingCount().getSingle();

  Selectable<int> _pendingCount() {
    final count = _db.ledgerEntries.id.count();
    final query = _db.selectOnly(_db.ledgerEntries)
      ..addColumns([count])
      ..where(_pending(_db.ledgerEntries));
    return query.map((row) => row.read(count) ?? 0);
  }

  /// Lines to send, in the order they were written, and the cursor of [uid].
  /// Another account than last time starts over: everything is sent again
  /// (the server ignores what it has) and read again.
  Future<({List<SyncLine> pending, int cursor})> begin(String uid) =>
      _db.transaction(() async {
        final state = await _db.select(_db.syncStates).getSingleOrNull();
        if (state?.uid != uid) {
          await _db.delete(_db.syncStates).go();
          await _db
              .into(_db.syncStates)
              .insert(SyncStatesCompanion.insert(uid: uid, cursor: 0));
          await _db
              .update(_db.ledgerEntries)
              .write(const LedgerEntriesCompanion(syncedAt: Value(null)));
        }
        final rows =
            await (_db.select(_db.ledgerEntries)
                  ..where(_pending)
                  ..orderBy([(t) => OrderingTerm.asc(t.rowId)]))
                .get();
        return (
          pending: [
            for (final r in rows)
              SyncLine(
                id: r.id,
                kind: r.kind,
                coinsDelta: r.coinsDelta,
                gemsDelta: r.gemsDelta,
                sourceRef: r.sourceRef,
                createdAt: r.createdAt,
              ),
          ],
          cursor: state?.uid == uid ? state!.cursor : 0,
        );
      });

  /// Writes the server's answer in one transaction. False, and nothing
  /// written, when this device changed account meanwhile (or was cleared).
  Future<bool> apply(
    String uid,
    Iterable<String> sentIds,
    SyncPage page,
    DateTime now,
  ) => _db.transaction(() async {
    final state = await _db.select(_db.syncStates).getSingleOrNull();
    if (state?.uid != uid || page.uid != uid) return false;
    final accepted = sentIds.where((id) => !page.held.contains(id)).toList();
    await (_db.update(_db.ledgerEntries)..where((t) => t.id.isIn(accepted)))
        .write(LedgerEntriesCompanion(syncedAt: Value(now)));
    for (final line in page.lines) {
      // The server's version of a line wins.
      await _db
          .into(_db.ledgerEntries)
          .insertOnConflictUpdate(
            LedgerEntriesCompanion.insert(
              id: line.id,
              kind: line.kind,
              coinsDelta: line.coinsDelta,
              gemsDelta: line.gemsDelta,
              sourceRef: line.sourceRef,
              createdAt: line.createdAt,
              syncedAt: Value(now),
            ),
          );
      for (final item in line.items) {
        if (line.kind == LedgerKind.refund.name) {
          await _takeBack(item);
        } else {
          await _db
              .into(_db.inventoryItems)
              .insert(
                InventoryItemsCompanion.insert(
                  itemId: item,
                  source: line.id,
                  acquiredAt: line.createdAt,
                ),
                mode: InsertMode.insertOrIgnore,
              );
        }
      }
    }
    await _db
        .update(_db.syncStates)
        .write(SyncStatesCompanion(cursor: Value(page.cursor)));
    return true;
  });

  /// A refunded pack takes its item back, unless the player also bought it
  /// in the game.
  Future<void> _takeBack(String item) async {
    final bought = await (_db.select(
      _db.ledgerEntries,
    )..where((t) => t.id.equals(LedgerIds.item(item)))).getSingleOrNull();
    if (bought != null) return;
    await (_db.delete(
      _db.inventoryItems,
    )..where((t) => t.itemId.equals(item))).go();
  }
}
