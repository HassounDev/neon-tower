import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/player_stats.dart';

class SharedPrefsPlayerStatsRepository implements PlayerStatsRepository {
  SharedPrefsPlayerStatsRepository(this._prefs);

  final SharedPreferences _prefs;

  static const key = 'profile.stats';

  @override
  PlayerStats load() {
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
}
