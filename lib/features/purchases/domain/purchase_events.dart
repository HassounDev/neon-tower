/// What happened to an App Store purchase (shown by the shop).
sealed class PurchaseEvent {
  const PurchaseEvent(this.productId);

  final String productId;
}

final class PurchasePending extends PurchaseEvent {
  const PurchasePending(super.productId);
}

/// Verified by the server and credited.
final class PurchaseCompleted extends PurchaseEvent {
  const PurchaseCompleted(
    super.productId, {
    required this.coins,
    required this.gems,
  });

  final int coins;
  final int gems;
}

final class PurchaseCanceled extends PurchaseEvent {
  const PurchaseCanceled(super.productId);
}

final class PurchaseFailed extends PurchaseEvent {
  const PurchaseFailed(super.productId, this.reason);

  final String reason;
}

/// Paid but not verified yet (offline / server down): credited later, the
/// App Store re-delivers the transaction.
final class PurchaseAwaitingVerification extends PurchaseEvent {
  const PurchaseAwaitingVerification(super.productId);
}
