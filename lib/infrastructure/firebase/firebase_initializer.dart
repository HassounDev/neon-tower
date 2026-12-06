import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Result of Firebase start-up. The game works the same when Firebase is
/// unavailable (no configuration, platform error, timeout): every
/// Firebase-backed service then falls back to its local / no-op
/// implementation, and nothing can be purchased.
class FirebaseStatus {
  const FirebaseStatus._({required this.available, this.reason});

  const FirebaseStatus.available() : this._(available: true);

  const FirebaseStatus.unavailable(String reason)
    : this._(available: false, reason: reason);

  /// Before / without initialization (also the test default).
  static const notInitialized = FirebaseStatus.unavailable('not initialized');

  final bool available;

  /// Technical reason when unavailable (debug output only).
  final String? reason;
}

/// Initializes Firebase once, in the background (the first screen never
/// waits for it); never throws; bounded by [timeout]. Same as Muslim
/// Prayer's initializer.
class FirebaseInitializer {
  FirebaseInitializer({
    required Future<void> Function() initializeApp,
    this.timeout = const Duration(seconds: 20),
  }) : _initializeApp = initializeApp;

  final Future<void> Function() _initializeApp;
  final Duration timeout;

  Future<FirebaseStatus>? _result;

  /// Number of real initialization attempts (tests: duplicate calls).
  int attempts = 0;

  /// Concurrent and repeated calls share one attempt.
  Future<FirebaseStatus> initialize() => _result ??= _run();

  Future<FirebaseStatus> _run() async {
    attempts++;
    try {
      await _initializeApp().timeout(timeout);
      return const FirebaseStatus.available();
    } on TimeoutException {
      return const FirebaseStatus.unavailable('initialization timed out');
    } on Object catch (e) {
      // Typically: no GoogleService-Info.plist in this build.
      return FirebaseStatus.unavailable(e.runtimeType.toString());
    }
  }
}

/// The start-up initializer, provided by main(). Null in tests: Firebase is
/// then unavailable.
final firebaseInitializerProvider = Provider<FirebaseInitializer?>(
  (ref) => null,
);

/// Firebase start-up, in the background.
final firebaseStatusProvider = FutureProvider<FirebaseStatus>((ref) async {
  final initializer = ref.watch(firebaseInitializerProvider);
  if (initializer == null) return FirebaseStatus.notInitialized;
  return initializer.initialize();
});

/// True once Firebase is ready (false before and without it).
final firebaseAvailableProvider = Provider<bool>(
  (ref) => ref.watch(firebaseStatusProvider).value?.available ?? false,
);
