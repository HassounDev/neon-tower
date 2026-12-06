import 'dart:async';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';

import '../../../infrastructure/backend/backend_api.dart';
import '../../../infrastructure/database/app_database.dart';
import '../../../infrastructure/store/store_gateway.dart';
import '../../wallet/domain/wallet.dart';
import '../domain/purchase_events.dart';

class StoreUnavailable implements Exception {
  const StoreUnavailable();
}

/// Orchestrates App Store purchases (docs/IAP_ARCHITECTURE.md §3):
///
/// - credits **only** what the server verified, under the ledger id
///   `purchase:<transactionId>` (a replay can never pay twice);
/// - finishes a transaction only after it was credited, or after the server
///   rejected it for good; transient failures leave it unfinished so the
///   App Store re-delivers it at the next launch;
/// - reconciles with the server's list of credited purchases at start.
class PurchaseCoordinator {
  PurchaseCoordinator({
    required StoreGateway store,
    required BackendApi backend,
    required LedgerRepository ledger,
    required AppDatabase database,
    required String Function() accountToken,
    required DateTime Function() now,
  }) : _store = store,
       _backend = backend,
       _ledger = ledger,
       _db = database,
       _accountToken = accountToken,
       _now = now;

  final StoreGateway _store;
  final BackendApi _backend;
  final LedgerRepository _ledger;
  final AppDatabase _db;
  final String Function() _accountToken;
  final DateTime Function() _now;

  final _events = StreamController<PurchaseEvent>.broadcast();
  StreamSubscription<List<StorePurchase>>? _subscription;

  /// Serialises transaction handling (one at a time, in arrival order).
  Future<void> _queue = Future.value();

  Stream<PurchaseEvent> get events => _events.stream;

  bool get canPurchase => _backend.canVerifyPurchases;

  /// Listens to the App Store (call once at app start, before any UI).
  void start() {
    _subscription ??= _store.purchaseUpdates.listen((purchases) {
      for (final purchase in purchases) {
        _queue = _queue.then((_) => handle(purchase)).catchError((Object e) {
          if (kDebugMode) debugPrint('Purchase handling failed: $e');
        });
      }
    });
  }

  Future<void> buy(String productId) async {
    if (!canPurchase) throw const StoreUnavailable();
    await _store.buy(productId, accountToken: _accountToken());
  }

  /// Handles one transaction update (public for tests).
  Future<void> handle(StorePurchase purchase) async {
    switch (purchase.status) {
      case StorePurchaseStatus.pending:
        _events.add(PurchasePending(purchase.productId));
      case StorePurchaseStatus.canceled:
        if (purchase.needsCompletion) await _store.complete(purchase);
        _events.add(PurchaseCanceled(purchase.productId));
      case StorePurchaseStatus.error:
        if (purchase.needsCompletion) await _store.complete(purchase);
        _events.add(
          PurchaseFailed(purchase.productId, purchase.errorMessage ?? 'error'),
        );
      case StorePurchaseStatus.purchased || StorePurchaseStatus.restored:
        await _deliver(purchase);
    }
  }

  Future<void> _deliver(StorePurchase purchase) async {
    final transactionId = purchase.transactionId;
    if (transactionId == null) {
      _events.add(PurchaseFailed(purchase.productId, 'no transaction id'));
      return;
    }
    // Already handled (re-delivered transaction): just finish it again.
    if (await _isProcessed(transactionId)) {
      await _store.complete(purchase);
      return;
    }
    final outcome = await _backend.verifyPurchase(
      transactionId: transactionId,
      productId: purchase.productId,
      signedTransaction: purchase.signedTransaction,
    );
    switch (outcome) {
      case PurchaseCredited(:final grant):
        await _credit(grant);
        await _store.complete(purchase);
        _events.add(
          PurchaseCompleted(
            purchase.productId,
            coins: grant.coins,
            gems: grant.gems,
          ),
        );
      case PurchaseRejected(:final reason):
        await _markProcessed(transactionId, purchase.productId, 'rejected');
        await _store.complete(purchase);
        _events.add(PurchaseFailed(purchase.productId, reason));
      case VerificationUnavailable():
        // Not finished: StoreKit keeps it and re-delivers it.
        _events.add(PurchaseAwaitingVerification(purchase.productId));
    }
  }

  /// Adds any purchase the server credited but this device has not.
  Future<int> reconcile() async {
    if (!_backend.canVerifyPurchases) return 0;
    var added = 0;
    for (final grant in await _backend.creditedPurchases()) {
      if (await _credit(grant)) added++;
    }
    return added;
  }

  /// Product ids credited on this device (once-per-account packs).
  Future<Set<String>> purchasedProducts() async {
    final rows = await (_db.select(
      _db.processedPurchases,
    )..where((t) => t.outcome.equals('credited'))).get();
    return {for (final r in rows) r.productId};
  }

  Future<bool> _credit(PurchaseGrant grant) async {
    final credited = await _ledger.credit(
      LedgerEntry(
        id: LedgerIds.purchase(grant.transactionId),
        kind: LedgerKind.purchase,
        coinsDelta: grant.coins,
        gemsDelta: grant.gems,
        sourceRef: grant.productId,
        createdAt: _now(),
      ),
      grantItems: grant.items,
    );
    await _markProcessed(grant.transactionId, grant.productId, 'credited');
    return credited;
  }

  Future<bool> _isProcessed(String transactionId) async =>
      await (_db.select(_db.processedPurchases)
            ..where((t) => t.transactionId.equals(transactionId)))
          .getSingleOrNull() !=
      null;

  Future<void> _markProcessed(
    String transactionId,
    String productId,
    String outcome,
  ) => _db
      .into(_db.processedPurchases)
      .insert(
        ProcessedPurchasesCompanion.insert(
          transactionId: transactionId,
          productId: productId,
          outcome: outcome,
          processedAt: _now(),
        ),
        mode: InsertMode.insertOrIgnore,
      );

  Future<void> dispose() async {
    await _subscription?.cancel();
    await _events.close();
  }
}
