import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

part 'app_database.g.dart';

// Code generation (Drift) — run with:
//   dart run build_runner build --force-jit --delete-conflicting-outputs
// (--force-jit, as in Muslim Prayer: the pinned Dart 3.10 cannot AOT-compile
// some builders.)

/// Wallet history: one immutable row per balance change.
@DataClassName('LedgerRow')
class LedgerEntries extends Table {
  TextColumn get id => text()();
  TextColumn get kind => text()();
  IntColumn get coinsDelta => integer()();
  IntColumn get gemsDelta => integer()();
  TextColumn get sourceRef => text()();
  DateTimeColumn get createdAt => dateTime()();

  /// When the account's ledger on the server had this line; null: to send.
  DateTimeColumn get syncedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Apple transactions already handled (credited or rejected), so a
/// re-delivered transaction is never processed twice.
@DataClassName('ProcessedPurchaseRow')
class ProcessedPurchases extends Table {
  TextColumn get transactionId => text()();
  TextColumn get productId => text()();

  /// credited | rejected
  TextColumn get outcome => text()();
  DateTimeColumn get processedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {transactionId};
}

/// Items owned forever (skins).
@DataClassName('InventoryRow')
class InventoryItems extends Table {
  TextColumn get itemId => text()();
  TextColumn get source => text()();
  DateTimeColumn get acquiredAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {itemId};
}

/// How far this device has read the server ledger of the account [uid]
/// (one row at most).
@DataClassName('SyncStateRow')
class SyncStates extends Table {
  TextColumn get uid => text()();
  IntColumn get cursor => integer()();

  @override
  Set<Column<Object>> get primaryKey => {uid};
}

/// The app's local database. Schema changes bump [schemaVersion] and add a
/// migration step (tested against the previous schema).
@DriftDatabase(
  tables: [LedgerEntries, ProcessedPurchases, InventoryItems, SyncStates],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  /// In-memory database (tests). Streams close synchronously so widget tests
  /// end without pending timers (same as Muslim Prayer's test database).
  AppDatabase.memory()
    : super(
        DatabaseConnection(
          NativeDatabase.memory(),
          closeStreamsSynchronously: true,
        ),
      );

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        // Existing lines stay "to send": the first sync uploads them all.
        await m.addColumn(ledgerEntries, ledgerEntries.syncedAt);
        await m.createTable(syncStates);
      }
    },
  );

  /// Deletes every row (account deletion).
  Future<void> clearAll() => transaction(() async {
    for (final table in allTables) {
      await delete(table).go();
    }
  });

  /// The on-device database in the app's support directory (not backed up
  /// to iCloud as user documents).
  static AppDatabase open() => AppDatabase(
    LazyDatabase(() async {
      final dir = await getApplicationSupportDirectory();
      return NativeDatabase.createInBackground(
        File(p.join(dir.path, 'neon_tower.sqlite')),
      );
    }),
  );
}

/// One database for the app, closed with the container.
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase.open();
  ref.onDispose(db.close);
  return db;
});
