import 'dart:async';

import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:neon_tower/features/wallet/data/drift_ledger_repository.dart';
import 'package:neon_tower/features/wallet/data/ledger_sync_store.dart';
import 'package:neon_tower/features/wallet/data/wallet_sync.dart';
import 'package:neon_tower/features/wallet/domain/wallet.dart';
import 'package:neon_tower/infrastructure/backend/ledger_sync_api.dart';
import 'package:neon_tower/infrastructure/database/app_database.dart';

import '../../helpers/fakes.dart';

void main() {
  final now = DateTime(2026, 12, 26, 12);
  late FakeLedgerServer server;
  late List<Phone> phones;

  setUp(() {
    // One database per phone, on purpose.
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    server = FakeLedgerServer();
    phones = [];
  });
  tearDown(() async {
    for (final p in phones) {
      p.sync.dispose();
      await p.db.close();
    }
  });

  Phone phone([String? uid = 'alice']) {
    final p = Phone(server, uid, now);
    phones.add(p);
    return p;
  }

  test('sends the whole history in order, once', () async {
    final p = phone();
    await p.earn('run:b', 10);
    await p.earn('run:a', 20);
    await p.spend('item:skin.sunset', 25, item: 'skin.sunset');
    expect(await p.sync.sync(), isTrue);
    expect(server.ids('alice'), ['run:b', 'run:a', 'item:skin.sunset']);
    expect(await p.sync.sync(), isTrue);
    expect(server.received.last, isEmpty);
    expect((await p.ledger.balance()).coins, 5);
  });

  test(
    'a second phone gets everything, purchases and items included',
    () async {
      final a = phone();
      await a.earn('run:a', 20);
      server.add(
        'alice',
        'purchase:t1',
        'purchase',
        gems: 60,
        items: ['skin.sunset'],
      );
      await a.sync.sync();
      final b = phone();
      await b.earn('run:b', 5);
      expect(await b.sync.sync(), isTrue);
      expect(await b.ledger.balance(), const Balance(coins: 25, gems: 60));
      expect(await b.ledger.ownedItems(), {'skin.sunset'});
      await a.sync.sync();
      expect(await a.ledger.balance(), await b.ledger.balance());
    },
  );

  test('a refund takes the Gems and the item back', () async {
    final p = phone();
    server.add(
      'alice',
      'purchase:t1',
      'purchase',
      gems: 60,
      items: ['skin.sunset'],
    );
    await p.sync.sync();
    server.add(
      'alice',
      'refund:t1',
      'refund',
      gems: -60,
      items: ['skin.sunset'],
    );
    await p.sync.sync();
    expect((await p.ledger.balance()).gems, 0);
    expect(await p.ledger.ownedItems(), isEmpty);
  });

  test('a refund leaves an item the player also bought in the game', () async {
    final p = phone();
    await p.earn('run:a', 2000);
    await p.spend('item:skin.sunset', 2000, item: 'skin.sunset');
    server
      ..add(
        'alice',
        'purchase:t1',
        'purchase',
        gems: 60,
        items: ['skin.sunset'],
      )
      ..add('alice', 'refund:t1', 'refund', gems: -60, items: ['skin.sunset']);
    await p.sync.sync();
    expect(await p.ledger.ownedItems(), {'skin.sunset'});
  });

  test('purchases are never sent by the phone', () async {
    final p = phone();
    await p.earn('purchase:t1', 100, kind: LedgerKind.purchase);
    await p.sync.sync();
    expect(server.received.expand((l) => l), isEmpty);
  });

  test('offline: nothing changes, sent later', () async {
    final p = phone();
    await p.earn('run:a', 20);
    server.online = false;
    expect(await p.sync.sync(), isFalse);
    expect((await p.ledger.balance()).coins, 20);
    server.online = true;
    expect(await p.sync.sync(), isTrue);
    expect(server.ids('alice'), ['run:a']);
  });

  test('answer lost: sent again, counted once', () async {
    final p = phone();
    await p.earn('run:a', 20);
    server.loseNextAnswer = true;
    expect(await p.sync.sync(), isFalse);
    expect(await p.sync.sync(), isTrue);
    expect(server.ids('alice'), ['run:a']);
    expect((await p.ledger.balance()).coins, 20);
  });

  test('held lines stay on the phone and are sent again', () async {
    final p = phone();
    await p.earn('run:a', 20);
    await p.earn('run:b', 5);
    server.held.add('run:a');
    expect(await p.sync.sync(), isTrue);
    expect(server.ids('alice'), ['run:b']);
    expect((await p.ledger.balance()).coins, 25);
    server.held.clear();
    await p.sync.sync();
    expect(server.received.last, ['run:a']);
    expect(server.ids('alice'), ['run:b', 'run:a']);
  });

  test('long histories go and come in several calls', () async {
    final a = phone();
    for (var i = 0; i < 450; i++) {
      await a.earn('run:$i', 1);
    }
    expect(await a.sync.sync(), isTrue);
    expect(
      server.received.map((l) => l.length),
      containsAllInOrder([200, 200, 50]),
    );
    final b = phone();
    expect(await b.sync.sync(), isTrue);
    expect((await b.ledger.balance()).coins, 450);
  });

  test('another account: everything is sent and read again', () async {
    server.uid = 'guest';
    final p = phone('guest');
    await p.earn('run:a', 20);
    await p.sync.sync();
    server.add('apple', 'run:old', 'reward', coins: 7);
    p.uid = 'apple';
    server.uid = 'apple';
    await p.sync.sync();
    expect(server.ids('apple'), ['run:old', 'run:a']);
    expect((await p.ledger.balance()).coins, 27);
  });

  test('account changed or cleared during the call: answer ignored', () async {
    final p = phone();
    server.add('alice', 'run:old', 'reward', coins: 7);
    server.during = p.db.clearAll;
    expect(await p.sync.sync(), isFalse);
    expect(await p.ledger.balance(), Balance.zero);
    server
      ..during = null
      ..answerAs = 'someone';
    expect(await p.sync.sync(), isFalse);
    expect(await p.ledger.balance(), Balance.zero);
  });

  test('no account: nothing is sent', () async {
    final p = phone(null);
    await p.earn('run:a', 20);
    expect(await p.sync.sync(), isFalse);
    expect(server.received, isEmpty);
  });

  test('calls made during a sync are one more sync, not many', () async {
    final p = phone();
    final gate = Completer<void>();
    server.during = () => gate.future;
    final first = p.sync.sync();
    await pumpEventQueue();
    final others = [p.sync.sync(), p.sync.sync(), p.sync.sync()];
    server.during = null;
    gate.complete();
    await Future.wait([first, ...others]);
    expect(server.received, hasLength(2));
  });

  test('exclusive work and syncs wait for each other', () async {
    final p = phone();
    final log = <String>[];
    server.during = () async => log.add('sync');
    final work = p.sync.exclusive(() async {
      log.add('start');
      await pumpEventQueue();
      log.add('end');
    });
    await Future.wait([work, p.sync.sync()]);
    expect(log, ['start', 'end', 'sync']);
    await expectLater(
      p.sync.exclusive<void>(() async => throw StateError('x')),
      throwsStateError,
    );
    expect(await p.sync.sync(), isTrue);
  });

  test('pending count: only what the phone must send', () async {
    final p = phone();
    final store = LedgerSyncStore(p.db);
    expect(await store.watchPendingCount().first, 0);
    await p.earn('purchase:t1', 1, kind: LedgerKind.purchase);
    await p.earn('run:a', 1);
    expect(await store.watchPendingCount().first, 1);
    await p.sync.sync();
    expect(await store.watchPendingCount().first, 0);
  });

  test('database version 1 → 2 keeps the wallet and sends it all', () async {
    final db = AppDatabase(
      NativeDatabase.memory(
        setup: (raw) => raw.execute('''
          CREATE TABLE ledger_entries (id TEXT NOT NULL, kind TEXT NOT NULL,
            coins_delta INTEGER NOT NULL, gems_delta INTEGER NOT NULL,
            source_ref TEXT NOT NULL, created_at INTEGER NOT NULL,
            PRIMARY KEY (id));
          CREATE TABLE processed_purchases (transaction_id TEXT NOT NULL,
            product_id TEXT NOT NULL, outcome TEXT NOT NULL,
            processed_at INTEGER NOT NULL, PRIMARY KEY (transaction_id));
          CREATE TABLE inventory_items (item_id TEXT NOT NULL,
            source TEXT NOT NULL, acquired_at INTEGER NOT NULL,
            PRIMARY KEY (item_id));
          INSERT INTO ledger_entries VALUES
            ('run:a', 'reward', 40, 0, 'infinity', 1765000000),
            ('purchase:t1', 'purchase', 0, 50, 'p', 1765000001);
          INSERT INTO inventory_items VALUES ('skin.ice', 'x', 1765000000);
          PRAGMA user_version = 1;
        '''),
      ),
    );
    addTearDown(db.close);
    final ledger = DriftLedgerRepository(db);
    expect(await ledger.balance(), const Balance(coins: 40, gems: 50));
    expect(await ledger.ownedItems(), {'skin.ice'});
    final start = await LedgerSyncStore(db).begin('alice');
    expect(start.pending.map((l) => l.id), ['run:a']);
    expect(start.cursor, 0);
  });

  test('server answers', () async {
    Future<SyncPage?> answer(Object? data) =>
        FunctionsLedgerSyncApi(
          call: (name, sent) async {
            expect(name, 'syncLedger');
            expect(sent['cursor'], 3);
            expect((sent['lines']! as List).single, {
              'id': 'run:a',
              'kind': 'reward',
              'coinsDelta': 1,
              'gemsDelta': 0,
              'sourceRef': 'infinity',
              'createdAt': now.millisecondsSinceEpoch,
            });
            if (data is Exception) throw data;
            return data;
          },
        ).sync(
          cursor: 3,
          lines: [
            SyncLine(
              id: 'run:a',
              kind: 'reward',
              coinsDelta: 1,
              gemsDelta: 0,
              sourceRef: 'infinity',
              createdAt: now,
            ),
          ],
        );
    final row = {
      'id': 'purchase:t',
      'kind': 'purchase',
      'coinsDelta': 0,
      'gemsDelta': 60,
      'sourceRef': 'p',
      'createdAt': 1000,
      'items': ['skin.sunset'],
    };
    final good = {
      'uid': 'u',
      'held': {'run:a': 'daily cap'},
      'lines': [row],
      'cursor': 4,
      'more': true,
    };
    final page = (await answer(good))!;
    expect(page.held, {'run:a'});
    expect(page.lines.single.items, ['skin.sunset']);
    expect((page.uid, page.cursor, page.more), ('u', 4, true));
    for (final bad in [
      null,
      'x',
      {...good, 'cursor': null},
      {
        ...good,
        'lines': [
          {...row, 'gemsDelta': '60'},
        ],
      },
      Exception('offline'),
    ]) {
      expect(await answer(bad), isNull);
    }
  });

  testWidgets('start(): a change is sent after the delay', (tester) async {
    final db = AppDatabase.memory();
    final sync = WalletSync(
      store: LedgerSyncStore(db),
      api: () => server,
      uid: () => 'alice',
      now: () => now,
    )..start();
    await db
        .into(db.ledgerEntries)
        .insert(
          LedgerEntriesCompanion.insert(
            id: 'run:a',
            kind: 'reward',
            coinsDelta: 1,
            gemsDelta: 0,
            sourceRef: 'infinity',
            createdAt: now,
            syncedAt: const Value(null),
          ),
        );
    await tester.pump(const Duration(seconds: 1));
    expect(server.received, isEmpty);
    await tester.pump(WalletSync.delay);
    await tester.pump();
    expect(server.ids('alice'), ['run:a']);
    sync.dispose();
    await db.close();
  });
}

/// One device with its own database.
class Phone {
  Phone(FakeLedgerServer server, this.uid, DateTime now) : _now = now {
    sync = WalletSync(
      store: LedgerSyncStore(db),
      api: () => server,
      uid: () => uid,
      now: () => now,
    );
  }

  final DateTime _now;
  String? uid;
  final AppDatabase db = AppDatabase.memory();
  late final DriftLedgerRepository ledger = DriftLedgerRepository(db);
  late final WalletSync sync;

  Future<void> earn(
    String id,
    int coins, {
    LedgerKind kind = LedgerKind.reward,
  }) => ledger.credit(
    LedgerEntry(
      id: id,
      kind: kind,
      coinsDelta: coins,
      sourceRef: 'infinity',
      createdAt: _now,
    ),
  );

  Future<void> spend(String id, int coins, {String? item}) => ledger.debit(
    LedgerEntry(
      id: id,
      kind: LedgerKind.spend,
      coinsDelta: -coins,
      sourceRef: 'x',
      createdAt: _now,
    ),
    grantItem: item,
  );
}
