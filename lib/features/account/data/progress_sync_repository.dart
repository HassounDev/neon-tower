import 'package:shared_preferences/shared_preferences.dart';

/// What progress sync remembers on this iPhone.
class ProgressSyncRepository {
  ProgressSyncRepository(this._prefs, this._newId);

  final SharedPreferences _prefs;
  final String Function() _newId;

  static const deviceKey = 'progress.device';
  static const uidKey = 'progress.uid';
  static const skinKey = 'progress.skin';

  /// Names this installation's own statistics on the server. New after
  /// [clear]: its counters start again from zero.
  Future<String> deviceId() async {
    final saved = _prefs.get(deviceKey);
    if (saved is String) return saved;
    final id = _newId();
    await _prefs.setString(deviceKey, id);
    return id;
  }

  /// The skin [uid] had after the last sync; null when that was another
  /// account, or never.
  String? syncedSkin(String uid) =>
      _prefs.get(uidKey) == uid ? _prefs.getString(skinKey) : null;

  Future<void> saveSynced(String uid, String skin) async {
    await _prefs.setString(skinKey, skin);
    await _prefs.setString(uidKey, uid);
  }

  Future<void> clear() async {
    for (final key in [deviceKey, uidKey, skinKey]) {
      await _prefs.remove(key);
    }
  }
}
