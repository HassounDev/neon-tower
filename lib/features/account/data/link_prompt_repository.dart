import 'package:shared_preferences/shared_preferences.dart';

/// When the "save your progress" suggestion was last shown.
class LinkPromptRepository {
  LinkPromptRepository(this._prefs);

  static const key = 'account.linkPromptAt';

  final SharedPreferences _prefs;

  DateTime? lastPromptAt() {
    final value = _prefs.get(key);
    return value is int
        ? DateTime.fromMillisecondsSinceEpoch(value, isUtc: true)
        : null;
  }

  Future<void> recordPrompt(DateTime at) =>
      _prefs.setInt(key, at.millisecondsSinceEpoch);

  Future<void> clear() => _prefs.remove(key);
}
