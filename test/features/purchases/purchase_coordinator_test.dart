import 'package:flutter_test/flutter_test.dart';
import 'package:neon_tower/features/purchases/data/purchase_coordinator.dart';
import 'package:neon_tower/features/purchases/domain/purchase_events.dart';
import 'package:neon_tower/features/wallet/data/drift_ledger_repository.dart';
import 'package:neon_tower/features/wallet/domain/wallet.dart';
import 'package:neon_tower/infrastructure/backend/backend_api.dart';
import 'package:neon_tower/infrastructure/database/app_database.dart';
import 'package:neon_tower/infrastructure/store/store_gateway.dart';

import '../../helpers/fakes.dart';

const gemsSmall = 'com.allcomp.neontower.gems.small';
const starter = 'com.allcomp.neontower.bundle.starter';

StorePurchase purchased(String tx, {String product = gemsSmall}) =>
    StorePurchase(
      productId: product,
      status: StorePurchaseStatus.purchased,
      transactionId: tx,
      signedTransaction: 'jws.$tx',
      needsCompletion: true,
    );

void main() {
  late AppDatabase db;
  late DriftLedgerRepository ledger;
  late FakeStoreGateway store;
  late FakeBackendApi backend;
  late PurchaseCoordinator coordinator;
  late List<PurchaseEvent> events;

  setUp(() {
    db = AppDatabase.memory();
    ledger = DriftLedgerRepository(db);
    store = FakeStoreGateway();
    backend = FakeBackendApi();
    coordinator = PurchaseCoordinator(
      store: store,
      backend: backend,
      ledger: ledger,
      database: db,
      accountToken: () => '11111111-2222-4333-8444-555555555555',
      now: () => DateTime.utc(2026, 12, 6),
    );
    events = [];
    coordinator.events.listen(events.add);
  });
  tearDown(() async {
    await coordinator.dispose();
    await db.close();
  });

  test('verified purchase: credited once, then finished', () async {
    await coordinator.handle(purchased('tx1'));
    expect(backend.verifyCalls, ['tx1']);
    expect(await ledger.balance(), const Balance(coins: 0, gems: 50));
    expect(store.completed, ['tx1']);
    await pumpEventQueue();
    expect(events.single, isA<PurchaseCompleted>());
  });

  test('re-delivered transaction is finished without paying twice', () async {
    await coordinator.handle(purchased('tx1'));
    await coordinator.handle(purchased('tx1'));
    expect(backend.verifyCalls, ['tx1'], reason: 'not verified again');
    expect((await ledger.balance()).gems, 50);
    expect(store.completed, ['tx1', 'tx1']);
  });

  test(
    'never credits on the client\'s word: rejected → nothing, finished',
    () async {
      backend.outcomes['bad'] = const PurchaseRejected('invalid signature');
      await coordinator.handle(purchased('bad'));
      expect(await ledger.balance(), Balance.zero);
      expect(store.completed, ['bad']);
      await pumpEventQueue();
      expect(events.single, isA<PurchaseFailed>());
      // A replay of a rejected transaction is not verified again.
      await coordinator.handle(purchased('bad'));
      expect(backend.verifyCalls, ['bad']);
    },
  );

  test(
    'server unavailable: nothing credited and NOT finished (re-delivery)',
    () async {
      backend.outcomes['tx2'] = const VerificationUnavailable('offline');
      await coordinator.handle(purchased('tx2'));
      expect(await ledger.balance(), Balance.zero);
      expect(store.completed, isEmpty);
      await pumpEventQueue();
      expect(events.single, isA<PurchaseAwaitingVerification>());

      // Next launch: StoreKit re-delivers, the server is back.
      backend.outcomes.remove('tx2');
      await coordinator.handle(purchased('tx2'));
      expect((await ledger.balance()).gems, 50);
      expect(store.completed, ['tx2']);
    },
  );

  test(
    'pending (Ask to Buy), canceled and error states credit nothing',
    () async {
      await coordinator.handle(
        const StorePurchase(
          productId: gemsSmall,
          status: StorePurchaseStatus.pending,
        ),
      );
      await coordinator.handle(
        const StorePurchase(
          productId: gemsSmall,
          status: StorePurchaseStatus.canceled,
          transactionId: 'c1',
          needsCompletion: true,
        ),
      );
      await coordinator.handle(
        const StorePurchase(
          productId: gemsSmall,
          status: StorePurchaseStatus.error,
          errorMessage: 'network',
        ),
      );
      expect(await ledger.balance(), Balance.zero);
      expect(backend.verifyCalls, isEmpty);
      expect(store.completed, ['c1']);
      await pumpEventQueue();
      expect(events.map((e) => e.runtimeType), [
        PurchasePending,
        PurchaseCanceled,
        PurchaseFailed,
      ]);
    },
  );

  test('bundles grant items; once-per-account packs are tracked', () async {
    backend.defaultGrant = (tx, product) => PurchaseGrant(
      transactionId: tx,
      productId: product,
      coins: 10000,
      gems: 60,
      items: const ['skin.sunset'],
    );
    await coordinator.handle(purchased('tx3', product: starter));
    expect(await ledger.balance(), const Balance(coins: 10000, gems: 60));
    expect(await ledger.ownedItems(), {'skin.sunset'});
    expect(await coordinator.purchasedProducts(), {starter});
  });

  test('stream updates are handled in order through start()', () async {
    coordinator.start();
    store
      ..emit(purchased('a'))
      ..emit(purchased('b'));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(backend.verifyCalls, ['a', 'b']);
    expect((await ledger.balance()).gems, 100);
  });

  test(
    'reconciliation adds server-credited purchases missing locally',
    () async {
      backend.credited.addAll(const [
        PurchaseGrant(transactionId: 'old1', productId: gemsSmall, gems: 50),
        PurchaseGrant(transactionId: 'old2', productId: gemsSmall, gems: 50),
      ]);
      await coordinator.handle(purchased('old1')); // already on device
      backend.verifyCalls.clear();
      expect(await coordinator.reconcile(), 1);
      expect((await ledger.balance()).gems, 100 + 0, reason: 'old1 not twice');
      expect(await coordinator.reconcile(), 0);
    },
  );

  test('without a backend nothing can be bought or credited', () async {
    backend.canVerifyPurchases = false;
    expect(coordinator.canPurchase, isFalse);
    await expectLater(
      coordinator.buy(gemsSmall),
      throwsA(isA<StoreUnavailable>()),
    );
    expect(store.bought, isEmpty);
    expect(await coordinator.reconcile(), 0);

    final noBackend = PurchaseCoordinator(
      store: store,
      backend: const NoBackendApi(),
      ledger: ledger,
      database: db,
      accountToken: () => 'x',
      now: DateTime.now,
    );
    await noBackend.handle(purchased('tx9'));
    expect(await ledger.balance(), Balance.zero);
    expect(store.completed, isEmpty, reason: 'kept for later verification');
    await noBackend.dispose();
  });

  test('buy passes the account token to StoreKit', () async {
    await coordinator.buy(gemsSmall);
    expect(store.bought.single, (
      gemsSmall,
      '11111111-2222-4333-8444-555555555555',
    ));
  });
}
