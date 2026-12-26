import 'package:cloud_functions/cloud_functions.dart';

import 'backend_api.dart';

/// Calls a callable Cloud Function with JSON-like data (injectable in tests).
typedef CallFunction =
    Future<Object?> Function(String name, Map<String, Object?> data);

/// [BackendApi] on Cloud Functions (europe-west1): `verifyPurchase` and
/// `listPurchases` (functions/src/index.ts). The signed-in Firebase user is
/// sent automatically with every call.
class FunctionsBackendApi implements BackendApi {
  FunctionsBackendApi({CallFunction? call}) : _call = call ?? _firebaseCall;

  static const region = 'europe-west1';
  static const timeout = Duration(seconds: 20);

  final CallFunction _call;

  static Future<Object?> _firebaseCall(
    String name,
    Map<String, Object?> data,
  ) async {
    final callable = FirebaseFunctions.instanceFor(
      region: region,
    ).httpsCallable(name, options: HttpsCallableOptions(timeout: timeout));
    return (await callable.call<Object?>(data)).data;
  }

  @override
  bool get canVerifyPurchases => true;

  @override
  Future<VerifyOutcome> verifyPurchase({
    required String transactionId,
    required String productId,
    required String signedTransaction,
  }) async {
    final Object? data;
    try {
      data = await _call('verifyPurchase', {
        'transactionId': transactionId,
        'signedTransaction': signedTransaction,
      });
    } on FirebaseFunctionsException catch (e) {
      // invalid-argument = this payload can never be valid; everything
      // else (unavailable, unauthenticated, internal, deadline…) is retried.
      return e.code == 'invalid-argument'
          ? PurchaseRejected(e.message ?? e.code)
          : VerificationUnavailable(e.code);
    } on Object catch (e) {
      return VerificationUnavailable('$e');
    }
    return parseVerifyResult(data);
  }

  /// Server response → outcome. Anything unexpected is "unavailable" (never
  /// credited, retried later).
  static VerifyOutcome parseVerifyResult(Object? data) {
    if (data is! Map) return const VerificationUnavailable('bad response');
    return switch (data['status']) {
      'credited' => switch (_grant(data['grant'])) {
        final grant? => PurchaseCredited(grant),
        null => const VerificationUnavailable('bad grant'),
      },
      // Bought with another account of this player (signed out since): left
      // unfinished, so the App Store delivers it again to the right one.
      'rejected' when data['reason'] == 'other account' =>
        const VerificationUnavailable('other account'),
      'rejected' => PurchaseRejected('${data['reason'] ?? 'rejected'}'),
      _ => const VerificationUnavailable('bad status'),
    };
  }

  @override
  Future<List<PurchaseGrant>> creditedPurchases() async {
    final data = await _call('listPurchases', const {});
    final list = data is Map ? data['purchases'] : null;
    if (list is! List) return const [];
    return [for (final item in list) ?_grant(item)];
  }

  static PurchaseGrant? _grant(Object? raw) {
    if (raw is! Map) return null;
    final transactionId = raw['transactionId'];
    final productId = raw['productId'];
    final coins = raw['coins'];
    final gems = raw['gems'];
    final items = raw['items'];
    if (transactionId is! String ||
        productId is! String ||
        coins is! int ||
        gems is! int ||
        coins < 0 ||
        gems < 0) {
      return null;
    }
    return PurchaseGrant(
      transactionId: transactionId,
      productId: productId,
      coins: coins,
      gems: gems,
      items: [
        if (items is List)
          for (final item in items)
            if (item is String) item,
      ],
    );
  }
}
