import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../storage/shared_preferences_provider.dart';

/// The token that binds App Store transactions to this player
/// (`appAccountToken`, a UUID). Until Firebase Authentication arrives
/// (step 3.6) it is a random per-install UUID kept on the device.
class AccountIdentity {
  AccountIdentity(this._prefs, [Random? random])
    : _random = random ?? Random.secure();

  final SharedPreferences _prefs;
  final Random _random;

  static const key = 'account.token';

  static final _uuid = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
  );

  String get accountToken {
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
  (ref) => AccountIdentity(ref.watch(sharedPreferencesProvider)),
);
