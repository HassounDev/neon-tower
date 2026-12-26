import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../firebase/firebase_initializer.dart';

/// The signed-in account as the app sees it (independent of the SDK).
class AccountInfo {
  const AccountInfo({
    required this.uid,
    required this.isAnonymous,
    this.appleLinked = false,
    this.email,
  });

  final String uid;

  /// Guest account (lost on reinstall unless linked).
  final bool isAnonymous;
  final bool appleLinked;

  /// Shared or private-relay email from Apple, if any.
  final String? email;
}

/// Result of linking the current account to Sign in with Apple.
sealed class LinkResult {
  const LinkResult();
}

/// Linked: same uid, so every server record and purchase stays attached.
final class Linked extends LinkResult {
  const Linked(this.account);

  final AccountInfo account;
}

/// The player closed the Apple sheet.
final class LinkCancelled extends LinkResult {
  const LinkCancelled();
}

/// This Apple ID already belongs to another NEON TOWER account (reinstall or
/// new device): resolved by the merge flow (docs/PHASE4_PLAN.md §2, step
/// 4.2). [pendingCredential] is the SDK credential to sign in with then.
final class AppleAccountInUse extends LinkResult {
  const AppleAccountInUse(this.pendingCredential);

  final Object? pendingCredential;
}

final class LinkFailed extends LinkResult {
  const LinkFailed(this.reason);

  final String reason;
}

/// Result of asking an Apple-linked player to sign in again before deletion.
sealed class AppleConfirmation {
  const AppleConfirmation();
}

/// Confirmed: [authorizationCode] lets the server revoke the Apple access
/// (single use, valid a few minutes).
final class AppleConfirmed extends AppleConfirmation {
  const AppleConfirmed(this.authorizationCode);

  final String authorizationCode;
}

final class AppleConfirmationCancelled extends AppleConfirmation {
  const AppleConfirmationCancelled();
}

/// The account no longer exists on the server (an earlier deletion whose
/// answer was lost).
final class AccountAlreadyDeleted extends AppleConfirmation {
  const AccountAlreadyDeleted();
}

final class AppleConfirmationFailed extends AppleConfirmation {
  const AppleConfirmationFailed(this.reason);

  final String reason;
}

/// The player's account, independent of the SDK.
abstract interface class AuthService {
  /// Signs in (anonymously the first time) and returns the user id; null
  /// when it cannot (offline first launch, Firebase unavailable). Never
  /// throws.
  Future<String?> ensureSignedIn();

  /// The current account (null before sign-in or without Firebase).
  AccountInfo? get current;

  /// Emits whenever the account changes (sign-in, link, sign-out).
  Stream<AccountInfo?> changes();

  /// Links the current (anonymous) account to Sign in with Apple. The uid
  /// does not change. Never throws.
  Future<LinkResult> linkWithApple();

  /// Leaves the guest and signs in to the Apple account it could not be
  /// linked to ([AppleAccountInUse]). The guest cannot be signed in to again:
  /// save its merge ticket first. Null when it worked; on any [LinkResult]
  /// the guest is still signed in. Never throws.
  Future<LinkResult?> switchToAppleAccount(AppleAccountInUse account);

  /// Asks for a new Apple sign-in with the linked Apple ID. Never throws.
  Future<AppleConfirmation> confirmWithApple();

  /// Forgets the account on this device. Never throws.
  Future<void> signOut();
}

/// Firebase Authentication: anonymous accounts that can be linked to Sign in
/// with Apple (docs/PHASE4_PLAN.md §1).
class FirebaseAccountAuthService implements AuthService {
  FirebaseAccountAuthService([this._injected]);

  final FirebaseAuth? _injected;

  /// Resolved on first use (constructing the adapter never touches the SDK).
  FirebaseAuth get _auth => _injected ?? FirebaseAuth.instance;

  static const timeout = Duration(seconds: 15);
  static const _appleProviderId = 'apple.com';

  static AccountInfo? _info(User? user) {
    if (user == null) return null;
    final apple = user.providerData
        .where((p) => p.providerId == _appleProviderId)
        .firstOrNull;
    return AccountInfo(
      uid: user.uid,
      isAnonymous: user.isAnonymous,
      appleLinked: apple != null,
      email: apple?.email ?? user.email,
    );
  }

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

  @override
  AccountInfo? get current => _info(_auth.currentUser);

  @override
  Stream<AccountInfo?> changes() => _auth.userChanges().map(_info);

  @override
  Future<LinkResult> linkWithApple() async {
    final user = _auth.currentUser;
    if (user == null) return const LinkFailed('not signed in');
    final before = _info(user)!;
    if (before.appleLinked) return Linked(before);
    try {
      final provider = AppleAuthProvider()..addScope('email');
      final result = await user.linkWithProvider(provider);
      await result.user?.reload();
      return Linked(_info(_auth.currentUser ?? result.user)!);
    } on FirebaseAuthException catch (e) {
      return switch (e.code) {
        'credential-already-in-use' ||
        'email-already-in-use' => AppleAccountInUse(e.credential),
        _ when _isCancel(e) => const LinkCancelled(),
        _ => LinkFailed(e.code),
      };
    } on Object catch (e) {
      return _isCancel(e) ? const LinkCancelled() : LinkFailed('$e');
    }
  }

  @override
  Future<LinkResult?> switchToAppleAccount(AppleAccountInUse account) async {
    final guest = _auth.currentUser?.uid;
    bool switched() {
      final user = _auth.currentUser;
      return user != null && user.uid != guest;
    }

    final credential = account.pendingCredential;
    if (credential is AuthCredential) {
      try {
        await _auth.signInWithCredential(credential);
      } on Object catch (e) {
        // Expired or already used: Apple is asked again below.
        if (kDebugMode) debugPrint('Apple credential refused: $e');
      }
      if (switched()) return null;
    }
    try {
      await _auth.signInWithProvider(AppleAuthProvider()..addScope('email'));
      return switched() ? null : const LinkFailed('same account');
    } on Object catch (e) {
      if (switched()) return null;
      return _isCancel(e) ? const LinkCancelled() : LinkFailed('$e');
    }
  }

  static const _cancelCodes = {
    'canceled',
    'cancelled',
    'web-context-canceled',
    'web-context-cancelled',
    'user-cancelled',
  };

  static bool _isCancel(Object e) {
    if (e is FirebaseAuthException) return _cancelCodes.contains(e.code);
    // An ASAuthorization cancel (error 1001) can surface as a platform
    // error rather than a FirebaseAuthException.
    final text = '$e';
    return text.contains('1001') || text.toLowerCase().contains('cancel');
  }

  @override
  Future<AppleConfirmation> confirmWithApple() async {
    final user = _auth.currentUser;
    if (user == null) return const AppleConfirmationFailed('not signed in');
    try {
      final result = await user.reauthenticateWithProvider(AppleAuthProvider());
      final code = result.additionalUserInfo?.authorizationCode;
      return code == null || code.isEmpty
          ? const AppleConfirmationFailed('no authorization code')
          : AppleConfirmed(code);
    } on FirebaseAuthException catch (e) {
      return switch (e.code) {
        'user-not-found' => const AccountAlreadyDeleted(),
        _ when _isCancel(e) => const AppleConfirmationCancelled(),
        _ => AppleConfirmationFailed(e.code),
      };
    } on Object catch (e) {
      return _isCancel(e)
          ? const AppleConfirmationCancelled()
          : AppleConfirmationFailed('$e');
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _auth.signOut();
    } on Object catch (e) {
      if (kDebugMode) debugPrint('Sign-out failed: $e');
    }
  }
}

/// No backend: no account.
class NoAuthService implements AuthService {
  const NoAuthService();

  @override
  Future<String?> ensureSignedIn() async => null;

  @override
  AccountInfo? get current => null;

  @override
  Stream<AccountInfo?> changes() => const Stream.empty();

  @override
  Future<LinkResult> linkWithApple() async =>
      const LinkFailed('accounts unavailable');

  @override
  Future<LinkResult?> switchToAppleAccount(AppleAccountInUse account) async =>
      const LinkFailed('accounts unavailable');

  @override
  Future<AppleConfirmation> confirmWithApple() async =>
      const AppleConfirmationFailed('accounts unavailable');

  @override
  Future<void> signOut() async {}
}

final authServiceProvider = Provider<AuthService>(
  (ref) => ref.watch(firebaseAvailableProvider)
      ? FirebaseAccountAuthService()
      : const NoAuthService(),
);

/// The signed-in user id (null without Firebase or before sign-in worked).
final authUidProvider = FutureProvider<String?>(
  (ref) => ref.watch(authServiceProvider).ensureSignedIn(),
);

/// The current account, kept up to date (link status, email). Null without
/// an account.
final accountInfoProvider = StreamProvider<AccountInfo?>((ref) async* {
  final auth = ref.watch(authServiceProvider);
  await ref.watch(authUidProvider.future);
  yield auth.current;
  yield* auth.changes();
});
