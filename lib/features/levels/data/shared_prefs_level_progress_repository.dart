import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/level_catalog.dart';

/// [LevelProgressRepository] storing `{levelId: stars}` as JSON.
class SharedPrefsLevelProgressRepository implements LevelProgressRepository {
  SharedPrefsLevelProgressRepository(this._prefs);

  final SharedPreferences _prefs;

  static const key = 'levels.stars';

  @override
  LevelProgress load() {
    final raw = _prefs.get(key);
    if (raw is! String) return LevelProgress.empty;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, Object?>) return LevelProgress.empty;
      return LevelProgress({
        for (final MapEntry(:key, :value) in decoded.entries)
          if (value is int && value > 0) key: value.clamp(1, 3),
      });
    } on FormatException {
      return LevelProgress.empty;
    }
  }

  @override
  Future<void> save(LevelProgress progress) =>
      _prefs.setString(key, jsonEncode(progress.stars));
}
