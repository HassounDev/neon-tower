import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../storage/shared_preferences_provider.dart';
import 'auth_service.dart';

/// The token that binds App Store transactions to the player
/// (`appAccountToken`, a UUID).
///
/// Signed in: `UUIDv5(uid, namespace)` — exactly what the server expects
/// (functions/src/purchases.ts), so a transaction can only be credited to
/// the account that made it. Without an account (no backend), a random
/// per-install UUID; purchases are disabled then anyway.
class AccountIdentity {
  AccountIdentity(this._prefs, {this.uid, Random? random})
    : _random = random ?? Random.secure();

  final SharedPreferences _prefs;
  final String? uid;
  final Random _random;

  /// Must equal ACCOUNT_TOKEN_NAMESPACE in functions/src/purchases.ts
  /// (checked by test/infrastructure/account_identity_test.dart). Never
  /// change it.
  static const namespace = '3072322c-ead0-44a7-8b64-cc6718c0eb9f';

  static const key = 'account.token';

  static final _uuid = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
  );

  static String tokenForUid(String uid) => const Uuid().v5(namespace, uid);

  String get accountToken {
    final uid = this.uid;
    if (uid != null) return tokenForUid(uid);
    final saved = _prefs.get(key);
    if (saved is String && _uuid.hasMatch(saved)) return saved;
    final token = _uuidV4();
    _prefs.setString(key, token).ignore();
    return token;
  }

  String _uuidV4() {
    final b = [for (var i = 0; i < 16; i++) _random.nextInt(256)];
    b[6] = (b[6] & 0x0f) | 0x40; // version 4
    b[8] = (b[8] & 0x3f) | 0x80; // RFC 4122 variant
    final hex = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }
}

final accountIdentityProvider = Provider<AccountIdentity>(
  (ref) => AccountIdentity(
    ref.watch(sharedPreferencesProvider),
    uid: ref.watch(authUidProvider).value,
  ),
);
