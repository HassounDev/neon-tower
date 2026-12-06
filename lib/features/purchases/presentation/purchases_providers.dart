import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/time/clock.dart';
import '../../../infrastructure/auth/account_identity.dart';
import '../../../infrastructure/backend/backend_api.dart';
import '../../../infrastructure/database/app_database.dart';
import '../../../infrastructure/store/store_gateway.dart';
import '../../wallet/presentation/wallet_providers.dart';
import '../data/purchase_coordinator.dart';
import '../domain/purchase_events.dart';

export '../domain/purchase_events.dart';

final purchaseCoordinatorProvider = Provider<PurchaseCoordinator>((ref) {
  final coordinator = PurchaseCoordinator(
    store: ref.watch(storeGatewayProvider),
    backend: ref.watch(backendApiProvider),
    ledger: ref.watch(ledgerRepositoryProvider),
    database: ref.watch(appDatabaseProvider),
    accountToken: () => ref.read(accountIdentityProvider).accountToken,
    now: ref.watch(clockProvider),
  );
  ref.onDispose(coordinator.dispose);
  // Listens from creation: whichever instance is alive handles StoreKit
  // updates (main() reads the provider at launch).
  coordinator.start();
  return coordinator;
});

/// Purchase progress shown by the shop.
class PurchaseUiState {
  const PurchaseUiState({this.busyProduct, this.lastEvent});

  /// A purchase sheet is open / a transaction is in flight.
  final String? busyProduct;
  final PurchaseEvent? lastEvent;
}

final purchasesControllerProvider =
    NotifierProvider<PurchasesController, PurchaseUiState>(
      PurchasesController.new,
    );

class PurchasesController extends Notifier<PurchaseUiState> {
  @override
  PurchaseUiState build() {
    final coordinator = ref.watch(purchaseCoordinatorProvider);
    final subscription = coordinator.events.listen((event) {
      state = PurchaseUiState(
        busyProduct: event is PurchasePending ? event.productId : null,
        lastEvent: event,
      );
      if (event is PurchaseCompleted) ref.invalidate(purchasedProductsProvider);
    });
    ref.onDispose(subscription.cancel);
    return const PurchaseUiState();
  }

  Future<void> buy(String productId) async {
    state = PurchaseUiState(busyProduct: productId);
    try {
      await ref.read(purchaseCoordinatorProvider).buy(productId);
    } on Object catch (e) {
      state = PurchaseUiState(lastEvent: PurchaseFailed(productId, '$e'));
    }
  }
}

/// Packs bought on this device (hides once-per-account packs).
final purchasedProductsProvider = FutureProvider<Set<String>>(
  (ref) => ref.watch(purchaseCoordinatorProvider).purchasedProducts(),
);
