import 'package:flutter_test/flutter_test.dart';
import 'package:neon_tower/features/settings/data/shared_prefs_settings_repository.dart';
import 'package:neon_tower/features/settings/domain/game_settings.dart';
import 'package:neon_tower/features/settings/presentation/settings_controller.dart';

import '../../../helpers/test_app.dart';

void main() {
  test('loads stored settings synchronously', () async {
    final container = testContainer(
      await testPreferences({SharedPrefsSettingsRepository.kSound: false}),
    );
    addTearDown(container.dispose);

    expect(container.read(settingsControllerProvider).soundEnabled, isFalse);
  });

  test('changes apply immediately and are persisted', () async {
    final prefs = await testPreferences();
    final container = testContainer(prefs);
    addTearDown(container.dispose);
    final controller = container.read(settingsControllerProvider.notifier);

    await controller.setSoundEnabled(false);
    await controller.setHapticsEnabled(false);
    await controller.setLanguage(AppLanguage.fr);

    const expected = GameSettings(
      soundEnabled: false,
      hapticsEnabled: false,
      language: AppLanguage.fr,
    );
    expect(container.read(settingsControllerProvider), expected);
    expect(SharedPrefsSettingsRepository(prefs).load(), expected);
  });

  test('language can go back to following the device', () async {
    final container = testContainer(
      await testPreferences({SharedPrefsSettingsRepository.kLanguage: 'fr'}),
    );
    addTearDown(container.dispose);

    await container.read(settingsControllerProvider.notifier).setLanguage(null);
    expect(container.read(settingsControllerProvider).language, isNull);
  });
}
