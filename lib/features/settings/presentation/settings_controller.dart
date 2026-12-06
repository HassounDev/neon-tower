import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/shared_prefs_settings_repository.dart';
import '../domain/game_settings.dart';

final settingsControllerProvider =
    NotifierProvider<SettingsController, GameSettings>(SettingsController.new);

/// Holds the current [GameSettings]. Every change applies immediately and is
/// persisted in the background.
class SettingsController extends Notifier<GameSettings> {
  @override
  GameSettings build() => ref.watch(settingsRepositoryProvider).load();

  Future<void> setSoundEnabled(bool enabled) =>
      _update(state.copyWith(soundEnabled: enabled));

  Future<void> setHapticsEnabled(bool enabled) =>
      _update(state.copyWith(hapticsEnabled: enabled));

  Future<void> setLanguage(AppLanguage? language) =>
      _update(state.copyWith(language: () => language));

  Future<void> _update(GameSettings next) async {
    if (next == state) return;
    state = next;
    await ref.read(settingsRepositoryProvider).save(next);
  }
}

extension AppLanguageX on AppLanguage {
  Locale get locale => Locale(code);
}
