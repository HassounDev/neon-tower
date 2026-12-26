import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../../infrastructure/backend/ledger_sync_api.dart';
import 'ledger_sync_store.dart';

/// Keeps the wallet and the account's ledger on the server equal
/// (docs/PHASE4_PLAN.md §3). The game never waits for it: offline, lines
/// wait in the local ledger until the next sync.
class WalletSync {
  WalletSync({
    required LedgerSyncStore store,
    required LedgerSyncApi Function() api,
    required String? Function() uid,
    required DateTime Function() now,
    Future<bool> Function(String uid)? then,
  }) : _then = then,
       _store = store,
       _api = api,
       _uid = uid,
       _now = now;

  /// Runs finished shortly after each other are sent together.
  static const delay = Duration(seconds: 30);

  final LedgerSyncStore _store;
  final LedgerSyncApi Function() _api;

  /// The account to sync; null when there is none, or none for now.
  final String? Function() _uid;
  final DateTime Function() _now;

  /// What else to sync once the wallet is up to date (the progress).
  final Future<bool> Function(String uid)? _then;

  StreamSubscription<int>? _subscription;
  Timer? _timer;
  Future<void> _queue = Future.value();
  Future<bool>? _waiting;
  bool _disposed = false;

  /// Syncs [delay] after each change of the wallet (called once by main()).
  void start() {
    _subscription ??= _store.watchPendingCount().listen((count) {
      _timer?.cancel();
      if (count > 0) _timer = Timer(delay, () => unawaited(sync()));
    });
  }

  /// Syncs now, after the sync in progress if any. True when this device and
  /// the server have the same lines (except held ones). Never throws.
  Future<bool> sync() => _waiting ??= exclusive(() {
    _waiting = null;
    return _run();
  });

  /// Lines the account doesn't have (after a sync: the held ones).
  Future<int> unsentCount() => _store.pendingCount();

  /// Runs [action] while no sync is in progress and none can start.
  Future<T> exclusive<T>(Future<T> Function() action) {
    final result = _queue.then((_) => action());
    _queue = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  Future<bool> _run() async {
    try {
      final uid = _uid();
      if (_disposed || uid == null) return false;
      var (:pending, :cursor) = await _store.begin(uid);
      var more = false;
      do {
        final batch = pending.sublist(
          0,
          min(pending.length, LedgerSyncApi.maxLines),
        );
        final page = await _api().sync(lines: batch, cursor: cursor);
        if (_disposed || page == null) return false;
        final sent = batch.map((l) => l.id);
        if (!await _store.apply(uid, sent, page, _now())) return false;
        pending = pending.sublist(batch.length);
        // A page that doesn't move forward would repeat for ever.
        more = page.more && page.cursor > cursor;
        cursor = page.cursor;
      } while (pending.isNotEmpty || more);
      return await _then?.call(uid) ?? true;
    } on Object catch (e) {
      if (kDebugMode) debugPrint('Wallet sync failed: $e');
      return false;
    }
  }

  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _subscription?.cancel().ignore();
  }
}
