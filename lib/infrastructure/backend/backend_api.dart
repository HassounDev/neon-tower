import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_service.dart';
import '../auth/pending_merge.dart';
import '../firebase/firebase_initializer.dart';
import '../remote_config/remote_config_service.dart';
import 'functions_backend_api.dart';

/// What the server credited for one verified purchase.
class PurchaseGrant {
  const PurchaseGrant({
    required this.transactionId,
    required this.productId,
    this.coins = 0,
    this.gems = 0,
    this.items = const [],
  });

  final String transactionId;
  final String productId;
  final int coins;
  final int gems;
  final List<String> items;
}

/// Outcome of server-side purchase verification.
sealed class VerifyOutcome {
  const VerifyOutcome();
}

/// Verified and credited (also returned, unchanged, for a replay).
final class PurchaseCredited extends VerifyOutcome {
  const PurchaseCredited(this.grant);

  final PurchaseGrant grant;
}

/// Definitively invalid (bad signature, wrong app, unknown product,
/// revoked, other account): never credited.
final class PurchaseRejected extends VerifyOutcome {
  const PurchaseRejected(this.reason);

  final String reason;
}

/// Could not verify now (offline, server down): retry later; the
/// transaction stays unfinished so the App Store re-delivers it.
final class VerificationUnavailable extends VerifyOutcome {
  const VerificationUnavailable(this.reason);

  final String reason;
}

/// The NEON TOWER backend (Cloud Functions), independent of the SDK.
abstract interface class BackendApi {
  /// Whether purchases can be verified at all (backend configured).
  bool get canVerifyPurchases;

  Future<VerifyOutcome> verifyPurchase({
    required String transactionId,
    required String productId,
    required String signedTransaction,
  });

  /// Every purchase the server credited to this account (reconciliation).
  Future<List<PurchaseGrant>> creditedPurchases();
}

/// No backend (no Firebase, not signed in, or purchases switched off):
/// nothing can be verified, so nothing purchased is ever credited.
class NoBackendApi implements BackendApi {
  const NoBackendApi();

  @override
  bool get canVerifyPurchases => false;

  @override
  Future<VerifyOutcome> verifyPurchase({
    required String transactionId,
    required String productId,
    required String signedTransaction,
  }) async => const VerificationUnavailable('no backend configured');

  @override
  Future<List<PurchaseGrant>> creditedPurchases() async => const [];
}

/// Remote Config switch for store purchases (default off): turned on once
/// the functions are deployed and the products exist (steps 3.7–3.8).
const purchasesEnabledParameter = 'purchases_enabled';

final purchasesEnabledProvider = Provider<bool>((ref) {
  ref.watch(remoteConfigRevisionProvider);
  return ref
          .watch(remoteConfigServiceProvider)
          .getString(purchasesEnabledParameter)
          .trim()
          .toLowerCase() ==
      'true';
});

/// Cloud Functions when Firebase is ready, the player is signed in and
/// purchases are switched on; otherwise no backend. Also off while a guest
/// waits to be merged: the server would refuse the guest's unfinished
/// purchases as another account's, and the App Store would forget them.
final backendApiProvider = Provider<BackendApi>((ref) {
  final ready =
      ref.watch(firebaseAvailableProvider) &&
      ref.watch(authUidProvider).value != null &&
      ref.watch(purchasesEnabledProvider) &&
      ref.watch(pendingMergeProvider) == null;
  return ready ? FunctionsBackendApi() : const NoBackendApi();
});
