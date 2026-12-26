import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/player_stats.dart';

class SharedPrefsPlayerStatsRepository implements PlayerStatsRepository {
  SharedPrefsPlayerStatsRepository(this._prefs);

  final SharedPreferences _prefs;

  static const key = 'profile.stats';
  static const othersKey = 'profile.stats.others';

  @override
  PlayerStats load() => _read(key);

  @override
  PlayerStats loadOthers() => _read(othersKey);

  PlayerStats _read(String key) {
    final raw = _prefs.get(key);
    if (raw is! String) return PlayerStats.zero;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, Object?>
          ? PlayerStats.fromJson(decoded)
          : PlayerStats.zero;
    } on FormatException {
      return PlayerStats.zero;
    }
  }

  @override
  Future<void> save(PlayerStats stats) =>
      _prefs.setString(key, jsonEncode(stats.toJson()));

  @override
  Future<void> saveOthers(PlayerStats stats) =>
      _prefs.setString(othersKey, jsonEncode(stats.toJson()));
}
