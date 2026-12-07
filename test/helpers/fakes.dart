import 'dart:async';

import 'package:neon_tower/infrastructure/audio/sound_service.dart';
import 'package:neon_tower/infrastructure/auth/auth_service.dart';
import 'package:neon_tower/infrastructure/backend/backend_api.dart';
import 'package:neon_tower/infrastructure/haptics/haptics_service.dart';
import 'package:neon_tower/infrastructure/store/store_gateway.dart';

/// Records the haptics the app asks for (no platform channel).
class FakeHapticsService implements HapticsService {
  final played = <String>[];

  @override
  Future<void> selection() async => played.add('selection');

  @override
  Future<void> light() async => played.add('light');

  @override
  Future<void> medium() async => played.add('medium');

  @override
  Future<void> heavy() async => played.add('heavy');
}

/// Records the sound effects the app asks for.
class FakeSoundService implements SoundService {
  final played = <SoundEffect>[];
  var preloaded = false;

  @override
  Future<void> preload() async => preloaded = true;

  @override
  Future<void> play(SoundEffect effect) async => played.add(effect);
}

/// In-memory App Store: scripted products and transactions, no StoreKit.
class FakeStoreGateway implements StoreGateway {
  FakeStoreGateway({this.available = true, Map<String, String>? prices})
    : prices = prices ?? {};

  bool available;

  /// productId → localized price ("0,99 €").
  final Map<String, String> prices;
  final _updates = StreamController<List<StorePurchase>>.broadcast();
  final bought = <(String, String)>[];
  final completed = <String?>[];

  bool get hasListener => _updates.hasListener;

  /// Emits a transaction update, as StoreKit would.
  void emit(StorePurchase purchase) => _updates.add([purchase]);

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<List<StoreProduct>> products(Set<String> ids) async => [
    for (final id in ids)
      if (prices[id] case final price?)
        StoreProduct(id: id, title: id, price: price),
  ];

  @override
  Stream<List<StorePurchase>> get purchaseUpdates => _updates.stream;

  @override
  Future<void> buy(String productId, {required String accountToken}) async =>
      bought.add((productId, accountToken));

  @override
  Future<void> complete(StorePurchase purchase) async =>
      completed.add(purchase.transactionId);
}

/// Server with scripted verification results.
class FakeBackendApi implements BackendApi {
  FakeBackendApi({this.canVerifyPurchases = true});

  @override
  bool canVerifyPurchases;

  /// transactionId → outcome; default: credited with [defaultGrant].
  final outcomes = <String, VerifyOutcome>{};
  PurchaseGrant Function(String transactionId, String productId)? defaultGrant;
  final credited = <PurchaseGrant>[];
  final verifyCalls = <String>[];

  @override
  Future<VerifyOutcome> verifyPurchase({
    required String transactionId,
    required String productId,
    required String signedTransaction,
  }) async {
    verifyCalls.add(transactionId);
    final outcome =
        outcomes[transactionId] ??
        PurchaseCredited(
          defaultGrant?.call(transactionId, productId) ??
              PurchaseGrant(
                transactionId: transactionId,
                productId: productId,
                gems: 50,
              ),
        );
    if (outcome case PurchaseCredited(:final grant)) credited.add(grant);
    return outcome;
  }

  @override
  Future<List<PurchaseGrant>> creditedPurchases() async => credited;
}

/// Scripted account: guest [uid] that can be linked to Apple.
class FakeAuthService implements AuthService {
  FakeAuthService({this.uid, this.linkResult});

  final String? uid;

  /// What [linkWithApple] returns (default: linked).
  LinkResult? linkResult;
  bool appleLinked = false;
  int linkCalls = 0;
  final _changes = StreamController<AccountInfo?>.broadcast();

  @override
  Future<String?> ensureSignedIn() async => uid;

  @override
  AccountInfo? get current => uid == null
      ? null
      : AccountInfo(
          uid: uid!,
          isAnonymous: !appleLinked,
          appleLinked: appleLinked,
          email: appleLinked ? 'relay@privaterelay.appleid.com' : null,
        );

  @override
  Stream<AccountInfo?> changes() => _changes.stream;

  @override
  Future<LinkResult> linkWithApple() async {
    linkCalls++;
    final result = linkResult;
    if (result != null) return result;
    appleLinked = true;
    _changes.add(current);
    return Linked(current!);
  }
}
