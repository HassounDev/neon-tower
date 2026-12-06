import 'game_settings.dart';

/// Persists [GameSettings]. Implemented in the data layer.
abstract interface class SettingsRepository {
  /// Returns the stored settings, or [GameSettings.defaults] for missing or
  /// unreadable values. Synchronous so the first frame uses the right
  /// language.
  GameSettings load();

  Future<void> save(GameSettings settings);
}
