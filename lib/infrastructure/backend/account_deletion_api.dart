import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../firebase/firebase_initializer.dart';
import 'functions_backend_api.dart';

/// What the server answered to a deletion request.
enum AccountDeletionOutcome {
  deleted,

  /// Deleted, but the player must remove the app's Apple access in the
  /// iPhone's settings.
  deletedAppleAccessRemains,

  /// Nothing is confirmed (offline, server error): try again.
  failed,
}

/// Deletes the signed-in player's account on the server. Separate from
/// [FunctionsBackendApi]'s provider: it must work even when purchases are
/// switched off.
abstract interface class AccountDeletionApi {
  /// [appleAuthorizationCode] comes from a fresh Apple sign-in and is
  /// required for an account linked to Apple. Never throws.
  Future<AccountDeletionOutcome> deleteAccount({
    String? appleAuthorizationCode,
  });
}

class FunctionsAccountDeletionApi implements AccountDeletionApi {
  FunctionsAccountDeletionApi({CallFunction? call})
    : _call = call ?? _firebaseCall;

  /// Longer than purchases: Apple is called and every document is deleted.
  static const timeout = Duration(seconds: 60);

  final CallFunction _call;

  static Future<Object?> _firebaseCall(
    String name,
    Map<String, Object?> data,
  ) async {
    final callable = FirebaseFunctions.instanceFor(
      region: FunctionsBackendApi.region,
    ).httpsCallable(name, options: HttpsCallableOptions(timeout: timeout));
    return (await callable.call<Object?>(data)).data;
  }

  @override
  Future<AccountDeletionOutcome> deleteAccount({
    String? appleAuthorizationCode,
  }) async {
    try {
      final data = await _call('deleteAccount', {
        'authorizationCode': ?appleAuthorizationCode,
      });
      if (data is! Map || data['status'] != 'deleted') {
        return AccountDeletionOutcome.failed;
      }
      return data['appleAccess'] == 'not-revoked'
          ? AccountDeletionOutcome.deletedAppleAccessRemains
          : AccountDeletionOutcome.deleted;
    } on Object {
      return AccountDeletionOutcome.failed;
    }
  }
}

class NoAccountDeletionApi implements AccountDeletionApi {
  const NoAccountDeletionApi();

  @override
  Future<AccountDeletionOutcome> deleteAccount({
    String? appleAuthorizationCode,
  }) async => AccountDeletionOutcome.failed;
}

final accountDeletionApiProvider = Provider<AccountDeletionApi>(
  (ref) => ref.watch(firebaseAvailableProvider)
      ? FunctionsAccountDeletionApi()
      : const NoAccountDeletionApi(),
);
