import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Remote configuration source, independent of the SDK (same contract as
/// Muslim Prayer). The game configuration built on it (defaults → last valid
/// → fetched and validated) arrives with the engine in Phase 2 and the
/// Firebase adapter in Phase 6.
abstract interface class RemoteConfigService {
  /// Registers the in-app defaults.
  Future<void> setDefaults(Map<String, String> defaults);

  /// Fetches and activates the latest values. Returns whether new values were
  /// activated. Throws on network / platform errors.
  Future<bool> fetchAndActivate();

  /// The active raw value of [key] ('' when absent).
  String getString(String key);
}

/// Mock adapter (no Firebase): only the in-app defaults.
class NoopRemoteConfigService implements RemoteConfigService {
  NoopRemoteConfigService();

  final _values = <String, String>{};

  @override
  Future<void> setDefaults(Map<String, String> defaults) async =>
      _values.addAll(defaults);

  @override
  Future<bool> fetchAndActivate() async => false;

  @override
  String getString(String key) => _values[key] ?? '';
}

final remoteConfigServiceProvider = Provider<RemoteConfigService>(
  (ref) => NoopRemoteConfigService(),
);
