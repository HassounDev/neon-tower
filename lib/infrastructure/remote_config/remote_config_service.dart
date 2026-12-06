import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/environment/app_environment.dart';
import '../firebase/firebase_initializer.dart';
import 'firebase_remote_config_service.dart';

/// Remote configuration source, independent of the SDK (same contract as
/// Muslim Prayer). Parameters: `economy_config`, `shop_promotions`,
/// `purchases_enabled` (docs/FIREBASE_ARCHITECTURE.md §6).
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

/// Firebase Remote Config once Firebase is ready; in-app defaults before
/// and without it.
final remoteConfigServiceProvider = Provider<RemoteConfigService>(
  (ref) => ref.watch(firebaseAvailableProvider)
      ? FirebaseRemoteConfigService(ref.watch(appEnvironmentProvider))
      : NoopRemoteConfigService(),
);

/// Increments each time fetched values were activated: providers that read
/// remote values watch it to refresh.
final remoteConfigRevisionProvider =
    NotifierProvider<RemoteConfigRevision, int>(RemoteConfigRevision.new);

class RemoteConfigRevision extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;
}
