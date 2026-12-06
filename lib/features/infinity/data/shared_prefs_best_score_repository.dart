import 'package:shared_preferences/shared_preferences.dart';

import '../domain/infinity_mode.dart';

class SharedPrefsBestScoreRepository implements BestScoreRepository {
  SharedPrefsBestScoreRepository(this._prefs);

  final SharedPreferences _prefs;

  static const key = 'infinity.best';

  @override
  int load() {
    final value = _prefs.get(key);
    return value is int && value > 0 ? value : 0;
  }

  @override
  Future<void> save(int score) => _prefs.setInt(key, score);
}
