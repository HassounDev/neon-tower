import 'dart:async';
import 'dart:io';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:neon_tower/features/shop/presentation/shop_providers.dart';
import 'package:neon_tower/infrastructure/auth/account_identity.dart';
import 'package:neon_tower/infrastructure/auth/auth_service.dart';
import 'package:neon_tower/infrastructure/backend/backend_api.dart';
import 'package:neon_tower/infrastructure/backend/functions_backend_api.dart';
import 'package:neon_tower/infrastructure/firebase/firebase_initializer.dart';
import 'package:neon_tower/infrastructure/remote_config/remote_config_service.dart';

import '../helpers/test_app.dart';

class _FakeRemoteConfig implements RemoteConfigService {
  _FakeRemoteConfig(this.values);

  final Map<String, String> values;

  @override
  Future<void> setDefaults(Map<String, String> defaults) async {}

  @override
  Future<bool> fetchAndActivate() async => true;

  @override
  String getString(String key) => values[key] ?? '';
}

class _FakeAuth implements AuthService {
  _FakeAuth(this.uid);

  final String? uid;

  @override
  Future<String?> ensureSignedIn() async => uid;
}

void main() {
  group('FirebaseInitializer', () {
    test('one shared attempt; success is available', () async {
      var calls = 0;
      final init = FirebaseInitializer(initializeApp: () async => calls++);
      final results = await Future.wait([init.initialize(), init.initialize()]);
      expect(results.every((s) => s.available), isTrue);
      expect(calls, 1);
      expect(init.attempts, 1);
    });

    test(
      'errors and timeouts make Firebase unavailable, never throw',
      () async {
        final failing = FirebaseInitializer(
          initializeApp: () async => throw StateError('no plist'),
        );
        expect((await failing.initialize()).available, isFalse);
        final slow = FirebaseInitializer(
          initializeApp: () => Completer<void>().future,
          timeout: const Duration(milliseconds: 10),
        );
        final status = await slow.initialize();
        expect(status.available, isFalse);
        expect(status.reason, 'initialization timed out');
      },
    );

    test('without an initializer (tests) Firebase is unavailable', () async {
      final container = testContainer(await testPreferences());
      addTearDown(container.dispose);
      expect(
        (await container.read(firebaseStatusProvider.future)).available,
        isFalse,
      );
      expect(container.read(authServiceProvider), isA<NoAuthService>());
      expect(await container.read(authUidProvider.future), isNull);
      expect(container.read(backendApiProvider), isA<NoBackendApi>());
    });
  });

  group('account token', () {
    test('equals the server\'s UUIDv5(uid) (functions/src/purchases.ts)', () {
      // Reference values computed with the server's uuid library.
      expect(
        AccountIdentity.tokenForUid('alice'),
        '947f2bb4-c77c-5308-af65-ea5e1072b154',
      );
      expect(
        AccountIdentity.tokenForUid('Xk3pQ9zLmN2RtYvA8bWc1dEf4gH5'),
        '469a8706-328a-575a-a107-4c3da30f3527',
      );
      final server = File('functions/src/purchases.ts').readAsStringSync();
      expect(
        server,
        contains('ACCOUNT_TOKEN_NAMESPACE = "${AccountIdentity.namespace}"'),
      );
    });

    test('signed in: uid-derived; otherwise a stable install UUID', () async {
      final prefs = await testPreferences();
      expect(
        AccountIdentity(prefs, uid: 'alice').accountToken,
        '947f2bb4-c77c-5308-af65-ea5e1072b154',
      );
      final local = AccountIdentity(prefs).accountToken;
      expect(local, isNot(contains('947f2bb4')));
      expect(AccountIdentity(prefs).accountToken, local);
    });
  });

  group('FunctionsBackendApi', () {
    test('maps server responses', () {
      final credited = FunctionsBackendApi.parseVerifyResult({
        'status': 'credited',
        'replay': false,
        'grant': {
          'transactionId': 't1',
          'productId': 'p',
          'coins': 10000,
          'gems': 60,
          'items': ['skin.sunset'],
        },
      });
      expect(credited, isA<PurchaseCredited>());
      final grant = (credited as PurchaseCredited).grant;
      expect(grant.coins, 10000);
      expect(grant.gems, 60);
      expect(grant.items, ['skin.sunset']);

      expect(
        FunctionsBackendApi.parseVerifyResult({
          'status': 'rejected',
          'reason': 'other account',
        }),
        isA<PurchaseRejected>(),
      );
      for (final bad in [
        null,
        'x',
        {'status': 'credited'},
        {
          'status': 'credited',
          'grant': {
            'transactionId': 't',
            'productId': 'p',
            'coins': -5,
            'gems': 0,
          },
        },
        {'status': '???'},
      ]) {
        expect(
          FunctionsBackendApi.parseVerifyResult(bad),
          isA<VerificationUnavailable>(),
          reason: '$bad',
        );
      }
    });

    test('transient errors are retried; invalid payloads rejected', () async {
      Future<VerifyOutcome> withError(Object error) =>
          FunctionsBackendApi(call: (_, _) async => throw error).verifyPurchase(
            transactionId: 't',
            productId: 'p',
            signedTransaction: 's',
          );

      expect(
        await withError(
          FirebaseFunctionsException(message: 'down', code: 'unavailable'),
        ),
        isA<VerificationUnavailable>(),
      );
      expect(
        await withError(
          FirebaseFunctionsException(message: 'no', code: 'unauthenticated'),
        ),
        isA<VerificationUnavailable>(),
      );
      expect(
        await withError(
          FirebaseFunctionsException(message: 'bad', code: 'invalid-argument'),
        ),
        isA<PurchaseRejected>(),
      );
      expect(
        await withError(const SocketException('offline')),
        isA<VerificationUnavailable>(),
      );
    });

    test(
      'sends the transaction to verifyPurchase; lists credited purchases',
      () async {
        final calls = <(String, Map<String, Object?>)>[];
        final api = FunctionsBackendApi(
          call: (name, data) async {
            calls.add((name, data));
            return name == 'listPurchases'
                ? {
                    'purchases': [
                      {
                        'transactionId': 'a',
                        'productId': 'p',
                        'coins': 0,
                        'gems': 50,
                        'items': <String>[],
                      },
                      {'broken': true},
                    ],
                  }
                : {'status': 'rejected', 'reason': 'x'};
          },
        );
        await api.verifyPurchase(
          transactionId: 't9',
          productId: 'p',
          signedTransaction: 'jws',
        );
        expect(calls.first.$1, 'verifyPurchase');
        expect(calls.first.$2, {
          'transactionId': 't9',
          'signedTransaction': 'jws',
        });
        final list = await api.creditedPurchases();
        expect(list.single.transactionId, 'a');
      },
    );
  });

  group('purchase gate', () {
    Future<ProviderContainer> container({
      required bool firebase,
      String? uid,
      Map<String, String> remote = const {},
    }) async {
      final c = testContainer(
        await testPreferences(),
        extra: [
          firebaseAvailableProvider.overrideWithValue(firebase),
          authServiceProvider.overrideWithValue(_FakeAuth(uid)),
          remoteConfigServiceProvider.overrideWithValue(
            _FakeRemoteConfig(remote),
          ),
        ],
      );
      addTearDown(c.dispose);
      await c.read(authUidProvider.future);
      return c;
    }

    test(
      'Cloud Functions only with Firebase, an account and the switch on',
      () async {
        final on = {purchasesEnabledParameter: 'true'};
        expect(
          (await container(
            firebase: true,
            uid: 'u',
            remote: on,
          )).read(backendApiProvider),
          isA<FunctionsBackendApi>(),
        );
        expect(
          (await container(firebase: true, uid: 'u')).read(backendApiProvider),
          isA<NoBackendApi>(),
          reason: 'switch off by default',
        );
        expect(
          (await container(
            firebase: true,
            uid: null,
            remote: on,
          )).read(backendApiProvider),
          isA<NoBackendApi>(),
          reason: 'not signed in',
        );
        expect(
          (await container(
            firebase: false,
            uid: 'u',
            remote: on,
          )).read(backendApiProvider),
          isA<NoBackendApi>(),
          reason: 'no Firebase',
        );
      },
    );

    test('promotions follow Remote Config refreshes', () async {
      final values = <String, String>{};
      final c = await container(firebase: true, uid: 'u', remote: values);
      expect(c.read(promotionsProvider), isEmpty);
      values[promotionsParameter] =
          '[{"productId":"com.allcomp.neontower.promo.weekend",'
          '"start":"2026-12-01T00:00:00Z","end":"2026-12-31T00:00:00Z"}]';
      expect(c.read(promotionsProvider), isEmpty, reason: 'not refreshed yet');
      c.read(remoteConfigRevisionProvider.notifier).bump();
      expect(c.read(promotionsProvider), hasLength(1));
    });
  });
}
