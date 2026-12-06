import 'package:firebase_remote_config/firebase_remote_config.dart';

import '../../core/environment/app_environment.dart';
import 'remote_config_service.dart';

/// Firebase Remote Config adapter (Muslim Prayer's). Production fetches at
/// most every 12 h; development every 15 min.
class FirebaseRemoteConfigService implements RemoteConfigService {
  FirebaseRemoteConfigService(
    AppEnvironment environment, [
    FirebaseRemoteConfig? remoteConfig,
  ]) : _injected = remoteConfig,
       _interval = minimumFetchInterval(environment);

  static Duration minimumFetchInterval(AppEnvironment environment) =>
      environment.isDevelopment
      ? const Duration(minutes: 15)
      : const Duration(hours: 12);

  static const fetchTimeout = Duration(seconds: 10);

  final FirebaseRemoteConfig? _injected;

  /// Resolved on first use (constructing the adapter never touches the SDK).
  FirebaseRemoteConfig get _rc => _injected ?? FirebaseRemoteConfig.instance;
  final Duration _interval;
  bool _configured = false;

  Future<void> _configure() async {
    if (_configured) return;
    await _rc.setConfigSettings(
      RemoteConfigSettings(
        fetchTimeout: fetchTimeout,
        minimumFetchInterval: _interval,
      ),
    );
    _configured = true;
  }

  @override
  Future<void> setDefaults(Map<String, String> defaults) async {
    await _configure();
    await _rc.setDefaults(defaults);
  }

  @override
  Future<bool> fetchAndActivate() async {
    await _configure();
    return _rc.fetchAndActivate();
  }

  @override
  String getString(String key) => _rc.getString(key);
}
