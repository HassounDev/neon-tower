import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Backend environment (separate Firebase projects, same bundle ID — see
/// docs/FIREBASE_ARCHITECTURE.md). Same rules as Muslim Prayer:
///
/// - debug / profile builds: [development];
/// - release builds: [production];
/// - `--dart-define=APP_ENV=dev|prod` overrides the choice (e.g. a release
///   TestFlight build against the development project for sandbox testing).
enum AppEnvironment {
  development,
  production;

  static AppEnvironment get current =>
      resolve(const String.fromEnvironment('APP_ENV'), isRelease: kReleaseMode);

  /// [define] is the APP_ENV value ('' when unset).
  static AppEnvironment resolve(String define, {required bool isRelease}) =>
      switch (define.trim().toLowerCase()) {
        'dev' || 'development' => development,
        'prod' || 'production' => production,
        _ => isRelease ? production : development,
      };

  bool get isDevelopment => this == development;
}

/// Overridden in `main()` with [AppEnvironment.current].
final appEnvironmentProvider = Provider<AppEnvironment>(
  (ref) => AppEnvironment.current,
);
