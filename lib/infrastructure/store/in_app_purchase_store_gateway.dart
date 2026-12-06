import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import 'store_gateway.dart';

/// [StoreGateway] on the `in_app_purchase` plugin (StoreKit 2 on iOS).
class InAppPurchaseStoreGateway implements StoreGateway {
  InAppPurchaseStoreGateway([InAppPurchase? iap]) : _injected = iap;

  final InAppPurchase? _injected;

  /// Resolved on first use: constructing the gateway never touches StoreKit.
  InAppPurchase get _iap => _injected ?? InAppPurchase.instance;

  final _details = <String, ProductDetails>{};

  /// Plugin objects needed to finish transactions, by transaction id.
  final _pending = <String, PurchaseDetails>{};

  @override
  Future<bool> isAvailable() async {
    try {
      return await _iap.isAvailable();
    } on Object catch (e) {
      if (kDebugMode) debugPrint('Store unavailable: $e');
      return false;
    }
  }

  @override
  Future<List<StoreProduct>> products(Set<String> ids) async {
    final response = await _iap.queryProductDetails(ids);
    for (final details in response.productDetails) {
      _details[details.id] = details;
    }
    return [
      for (final d in response.productDetails)
        StoreProduct(id: d.id, title: d.title, price: d.price),
    ];
  }

  @override
  Stream<List<StorePurchase>> get purchaseUpdates =>
      _iap.purchaseStream.map((list) => list.map(_convert).toList());

  StorePurchase _convert(PurchaseDetails p) {
    final id = p.purchaseID;
    if (id != null && p.pendingCompletePurchase) _pending[id] = p;
    return StorePurchase(
      productId: p.productID,
      status: switch (p.status) {
        PurchaseStatus.pending => StorePurchaseStatus.pending,
        PurchaseStatus.purchased => StorePurchaseStatus.purchased,
        PurchaseStatus.restored => StorePurchaseStatus.restored,
        PurchaseStatus.canceled => StorePurchaseStatus.canceled,
        PurchaseStatus.error => StorePurchaseStatus.error,
      },
      transactionId: id,
      signedTransaction: p.verificationData.serverVerificationData,
      needsCompletion: p.pendingCompletePurchase,
      errorMessage: p.error?.message,
    );
  }

  @override
  Future<void> buy(String productId, {required String accountToken}) async {
    final details =
        _details[productId] ??
        (await _iap.queryProductDetails({
          productId,
        })).productDetails.where((d) => d.id == productId).firstOrNull;
    if (details == null) {
      throw StateError('product $productId is not available');
    }
    await _iap.buyConsumable(
      purchaseParam: PurchaseParam(
        productDetails: details,
        applicationUserName: accountToken,
      ),
      // Consumed when completed; the app credits only after server checks.
      autoConsume: true,
    );
  }

  @override
  Future<void> complete(StorePurchase purchase) async {
    final details = _pending.remove(purchase.transactionId);
    if (details != null) await _iap.completePurchase(details);
  }

  void dispose() => _pending.clear();
}
