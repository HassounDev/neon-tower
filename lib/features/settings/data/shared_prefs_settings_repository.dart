import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../infrastructure/storage/shared_preferences_provider.dart';
import '../domain/game_settings.dart';
import '../domain/settings_repository.dart';

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => SharedPrefsSettingsRepository(ref.watch(sharedPreferencesProvider)),
);

/// [SettingsRepository] backed by [SharedPreferences].
class SharedPrefsSettingsRepository implements SettingsRepository {
  SharedPrefsSettingsRepository(this._prefs);

  final SharedPreferences _prefs;

  static const kSound = 'settings.sound';
  static const kHaptics = 'settings.haptics';
  static const kLanguage = 'settings.language';

  @override
  GameSettings load() {
    const d = GameSettings.defaults;
    return GameSettings(
      soundEnabled: _bool(kSound) ?? d.soundEnabled,
      hapticsEnabled: _bool(kHaptics) ?? d.hapticsEnabled,
      language: AppLanguage.fromCode(_string(kLanguage)),
    );
  }

  @override
  Future<void> save(GameSettings settings) async {
    final language = settings.language;
    await Future.wait([
      _prefs.setBool(kSound, settings.soundEnabled),
      _prefs.setBool(kHaptics, settings.hapticsEnabled),
      if (language == null)
        _prefs.remove(kLanguage)
      else
        _prefs.setString(kLanguage, language.code),
    ]);
  }

  /// A value of the wrong type (corrupted / older format) reads as missing.
  bool? _bool(String key) {
    final value = _prefs.get(key);
    return value is bool ? value : null;
  }

  String? _string(String key) {
    final value = _prefs.get(key);
    return value is String ? value : null;
  }
}
