import 'package:shared_preferences/shared_preferences.dart';

import '../domain/interstitial_pacing.dart';

/// Interstitial pacing survives restarts (so quitting the app does not reset
/// the frequency).
class AdsStateRepository {
  AdsStateRepository(this._prefs);

  static const _completed = 'ads.completedRuns';
  static const _since = 'ads.runsSinceInterstitial';
  static const _last = 'ads.lastFullScreenAt';

  final SharedPreferences _prefs;

  PacingState load() {
    int count(String key) => switch (_prefs.get(key)) {
      final int v when v >= 0 => v,
      _ => 0,
    };
    final last = _prefs.get(_last);
    return PacingState(
      completedRuns: count(_completed),
      runsSinceInterstitial: count(_since),
      lastFullScreenAt: last is int
          ? DateTime.fromMillisecondsSinceEpoch(last, isUtc: true)
          : null,
    );
  }

  Future<void> save(PacingState s) async {
    await _prefs.setInt(_completed, s.completedRuns);
    await _prefs.setInt(_since, s.runsSinceInterstitial);
    final last = s.lastFullScreenAt;
    if (last != null) {
      await _prefs.setInt(_last, last.millisecondsSinceEpoch);
    }
  }
}
