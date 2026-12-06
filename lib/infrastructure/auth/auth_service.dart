import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../firebase/firebase_initializer.dart';

/// The player's account, independent of the SDK.
abstract interface class AuthService {
  /// Signs in (anonymously the first time) and returns the user id; null
  /// when it cannot (offline first launch, Firebase unavailable). Never
  /// throws.
  Future<String?> ensureSignedIn();
}

/// Firebase Authentication, anonymous accounts (docs/FIREBASE_ARCHITECTURE.md
/// §3). The account persists on the device; Sign in with Apple linking comes
/// in Phase 4.
class FirebaseAnonymousAuthService implements AuthService {
  FirebaseAnonymousAuthService([this._injected]);

  final FirebaseAuth? _injected;

  /// Resolved on first use (constructing the adapter never touches the SDK).
  FirebaseAuth get _auth => _injected ?? FirebaseAuth.instance;

  static const timeout = Duration(seconds: 15);

  @override
  Future<String?> ensureSignedIn() async {
    try {
      final current = _auth.currentUser;
      if (current != null) return current.uid;
      final credential = await _auth.signInAnonymously().timeout(timeout);
      return credential.user?.uid;
    } on Object catch (e) {
      if (kDebugMode) debugPrint('Anonymous sign-in failed: $e');
      return null;
    }
  }
}

/// No backend: no account.
class NoAuthService implements AuthService {
  const NoAuthService();

  @override
  Future<String?> ensureSignedIn() async => null;
}

final authServiceProvider = Provider<AuthService>(
  (ref) => ref.watch(firebaseAvailableProvider)
      ? FirebaseAnonymousAuthService()
      : const NoAuthService(),
);

/// The signed-in user id (null without Firebase or before sign-in worked).
final authUidProvider = FutureProvider<String?>(
  (ref) => ref.watch(authServiceProvider).ensureSignedIn(),
);
