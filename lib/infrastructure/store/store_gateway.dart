import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'in_app_purchase_store_gateway.dart';

/// A product as the App Store sells it. The price is Apple's localized
/// string; the app never stores prices.
class StoreProduct {
  const StoreProduct({
    required this.id,
    required this.title,
    required this.price,
  });

  final String id;
  final String title;

  /// Localized price, e.g. "0,99 €".
  final String price;
}

enum StorePurchaseStatus { pending, purchased, restored, canceled, error }

/// A transaction update from the App Store.
class StorePurchase {
  const StorePurchase({
    required this.productId,
    required this.status,
    this.transactionId,
    this.signedTransaction = '',
    this.needsCompletion = false,
    this.errorMessage,
  });

  final String productId;
  final StorePurchaseStatus status;

  /// Apple transaction id (null for pending / canceled).
  final String? transactionId;

  /// StoreKit 2 JWS, verified by the server.
  final String signedTransaction;

  /// The transaction must be finished with [StoreGateway.complete].
  final bool needsCompletion;
  final String? errorMessage;
}

/// The App Store, independent of the plugin (tests use a fake).
abstract interface class StoreGateway {
  Future<bool> isAvailable();

  /// Products found in App Store Connect (unknown ids are omitted).
  Future<List<StoreProduct>> products(Set<String> ids);

  /// Every transaction update, including ones re-delivered at launch.
  Stream<List<StorePurchase>> get purchaseUpdates;

  /// Starts a purchase; the outcome arrives on [purchaseUpdates].
  /// [accountToken] (a UUID) binds the transaction to the player's account.
  Future<void> buy(String productId, {required String accountToken});

  /// Finishes a transaction: only after its content was delivered.
  Future<void> complete(StorePurchase purchase);
}

final storeGatewayProvider = Provider<StoreGateway>((ref) {
  final gateway = InAppPurchaseStoreGateway();
  ref.onDispose(gateway.dispose);
  return gateway;
});
