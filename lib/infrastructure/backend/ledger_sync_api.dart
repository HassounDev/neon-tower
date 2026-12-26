import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../firebase/firebase_initializer.dart';
import 'functions_backend_api.dart';

/// One wallet line as exchanged with the server.
class SyncLine {
  const SyncLine({
    required this.id,
    required this.kind,
    required this.coinsDelta,
    required this.gemsDelta,
    required this.sourceRef,
    required this.createdAt,
    this.items = const [],
  });

  final String id;
  final String kind;
  final int coinsDelta;
  final int gemsDelta;
  final String sourceRef;
  final DateTime createdAt;

  /// Items given with it, or taken back by a refund (server lines only).
  final List<String> items;

  Map<String, Object> toJson() => {
    'id': id,
    'kind': kind,
    'coinsDelta': coinsDelta,
    'gemsDelta': gemsDelta,
    'sourceRef': sourceRef,
    'createdAt': createdAt.millisecondsSinceEpoch,
  };

  static SyncLine? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final kind = raw['kind'];
    final coins = raw['coinsDelta'];
    final gems = raw['gemsDelta'];
    final source = raw['sourceRef'];
    final createdAt = raw['createdAt'];
    final items = raw['items'];
    if (id is! String ||
        kind is! String ||
        coins is! int ||
        gems is! int ||
        source is! String ||
        createdAt is! int ||
        items is! List) {
      return null;
    }
    return SyncLine(
      id: id,
      kind: kind,
      coinsDelta: coins,
      gemsDelta: gems,
      sourceRef: source,
      createdAt: DateTime.fromMillisecondsSinceEpoch(createdAt),
      items: items.whereType<String>().toList(),
    );
  }
}

/// The server's answer to one sync call.
class SyncPage {
  const SyncPage({
    required this.uid,
    required this.lines,
    required this.cursor,
    this.held = const {},
    this.more = false,
  });

  /// The account the server used.
  final String uid;

  /// Lines this device didn't have, oldest first.
  final List<SyncLine> lines;
  final int cursor;

  /// Ids the server doesn't accept for now: kept here and sent again later.
  final Set<String> held;
  final bool more;

  /// Null when anything is unexpected: nothing is applied, retried later.
  static SyncPage? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final uid = raw['uid'];
    final cursor = raw['cursor'];
    final held = raw['held'];
    final rows = raw['lines'];
    if (uid is! String || cursor is! int || held is! Map || rows is! List) {
      return null;
    }
    final lines = [for (final row in rows) ?SyncLine.fromJson(row)];
    if (lines.length != rows.length) return null;
    return SyncPage(
      uid: uid,
      lines: lines,
      cursor: cursor,
      held: held.keys.whereType<String>().toSet(),
      more: raw['more'] == true,
    );
  }
}

/// Wallet sync on the server (functions/src/ledger_sync.ts).
abstract interface class LedgerSyncApi {
  /// The server's limit per call.
  static const maxLines = 200;

  /// Sends new [lines] and gets everything after [cursor]. Null when it
  /// can't be done now. Safe to repeat. Never throws.
  Future<SyncPage?> sync({required List<SyncLine> lines, required int cursor});
}

class FunctionsLedgerSyncApi implements LedgerSyncApi {
  FunctionsLedgerSyncApi({CallFunction? call}) : _call = call ?? _firebaseCall;

  static const timeout = Duration(seconds: 30);

  final CallFunction _call;

  static Future<Object?> _firebaseCall(
    String name,
    Map<String, Object?> data,
  ) async {
    final callable = FirebaseFunctions.instanceFor(
      region: FunctionsBackendApi.region,
    ).httpsCallable(name, options: HttpsCallableOptions(timeout: timeout));
    return (await callable.call<Object?>(data)).data;
  }

  @override
  Future<SyncPage?> sync({
    required List<SyncLine> lines,
    required int cursor,
  }) async {
    try {
      return SyncPage.fromJson(
        await _call('syncLedger', {
          'lines': [for (final line in lines) line.toJson()],
          'cursor': cursor,
        }),
      );
    } on Object {
      return null;
    }
  }
}

class NoLedgerSyncApi implements LedgerSyncApi {
  const NoLedgerSyncApi();

  @override
  Future<SyncPage?> sync({
    required List<SyncLine> lines,
    required int cursor,
  }) async => null;
}

final ledgerSyncApiProvider = Provider<LedgerSyncApi>(
  (ref) => ref.watch(firebaseAvailableProvider)
      ? FunctionsLedgerSyncApi()
      : const NoLedgerSyncApi(),
);
