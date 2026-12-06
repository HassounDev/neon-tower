import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/daily_reward.dart';

class SharedPrefsDailyRewardRepository implements DailyRewardRepository {
  SharedPrefsDailyRewardRepository(this._prefs);

  final SharedPreferences _prefs;

  static const key = 'rewards.daily';

  static final _date = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  @override
  DailyRewardState load() {
    final raw = _prefs.get(key);
    if (raw is! String) return DailyRewardState.initial;
    try {
      final json = jsonDecode(raw);
      if (json is! Map<String, Object?>) return DailyRewardState.initial;
      final last = json['lastClaim'];
      final streak = json['streak'];
      if (last is! String || !_date.hasMatch(last) || streak is! int) {
        return DailyRewardState.initial;
      }
      return DailyRewardState(lastClaim: last, streak: streak.clamp(0, 7));
    } on FormatException {
      return DailyRewardState.initial;
    }
  }

  @override
  Future<void> save(DailyRewardState state) => _prefs.setString(
    key,
    jsonEncode({'lastClaim': state.lastClaim, 'streak': state.streak}),
  );
}
