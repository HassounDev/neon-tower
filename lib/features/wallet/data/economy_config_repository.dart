import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../infrastructure/remote_config/remote_config_service.dart';
import '../domain/economy_config.dart';

/// Active economy configuration: in-app defaults → last known valid (stored)
/// → fetched and validated (Muslim Prayer's AppConfigRepository pattern).
/// Never throws; offline or without Firebase the stored / default values
/// stay active.
class EconomyConfigRepository {
  EconomyConfigRepository(this._prefs, this._remote);

  static const storageKey = 'economy.lastValid';

  final SharedPreferences _prefs;
  final RemoteConfigService _remote;

  EconomyConfig initial() {
    final stored = _prefs.get(storageKey);
    if (stored is String) {
      try {
        return EconomyConfig.parse(stored);
      } on InvalidEconomyConfig {
        _prefs.remove(storageKey).ignore();
      }
    }
    return EconomyConfig.defaults;
  }

  /// Returns the configuration to use: the remote one if valid, else
  /// [current].
  Future<EconomyConfig> refresh(EconomyConfig current) async {
    try {
      await _remote.setDefaults({
        EconomyConfig.parameterKey: EconomyConfig.defaults.toJsonString(),
      });
      await _remote.fetchAndActivate();
    } on Object catch (e) {
      if (kDebugMode) debugPrint('Economy config fetch failed: $e');
      return current;
    }
    final raw = _remote.getString(EconomyConfig.parameterKey);
    if (raw.isEmpty) return current;
    try {
      final config = EconomyConfig.parse(raw);
      await _prefs.setString(storageKey, config.toJsonString());
      return config;
    } on InvalidEconomyConfig catch (e) {
      if (kDebugMode) debugPrint('Economy config rejected: $e');
      return current;
    }
  }
}
