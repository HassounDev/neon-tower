import 'package:flutter_test/flutter_test.dart';
import 'package:neon_tower/features/settings/data/shared_prefs_settings_repository.dart';
import 'package:neon_tower/features/settings/domain/game_settings.dart';

import '../../../helpers/test_app.dart';

void main() {
  test('empty storage gives the defaults', () async {
    final repo = SharedPrefsSettingsRepository(await testPreferences());
    expect(repo.load(), GameSettings.defaults);
  });

  test('save then load round-trips every field', () async {
    final prefs = await testPreferences();
    const settings = GameSettings(
      soundEnabled: false,
      hapticsEnabled: false,
      language: AppLanguage.fr,
    );
    await SharedPrefsSettingsRepository(prefs).save(settings);
    expect(SharedPrefsSettingsRepository(prefs).load(), settings);
  });

  test('saving "follow the device" removes the language key', () async {
    final prefs = await testPreferences({
      SharedPrefsSettingsRepository.kLanguage: 'fr',
    });
    await SharedPrefsSettingsRepository(
      prefs,
    ).save(GameSettings.defaults.copyWith(language: () => null));
    expect(prefs.containsKey(SharedPrefsSettingsRepository.kLanguage), isFalse);
  });

  test('unknown or wrongly typed values fall back to defaults', () async {
    final repo = SharedPrefsSettingsRepository(
      await testPreferences({
        SharedPrefsSettingsRepository.kSound: 'yes',
        SharedPrefsSettingsRepository.kHaptics: 1,
        SharedPrefsSettingsRepository.kLanguage: 'xx',
      }),
    );
    expect(repo.load(), GameSettings.defaults);
  });
}
