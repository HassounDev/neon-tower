/// Languages the game is translated into. English first: it is the fallback.
enum AppLanguage {
  en('English'),
  fr('Français');

  const AppLanguage(this.nativeName);

  /// Endonym, shown untranslated in the language picker.
  final String nativeName;

  String get code => name;

  static AppLanguage? fromCode(String? code) {
    for (final language in values) {
      if (language.code == code) return language;
    }
    return null;
  }
}

/// User preferences. Pure Dart (no Flutter types).
class GameSettings {
  const GameSettings({
    required this.soundEnabled,
    required this.hapticsEnabled,
    this.language,
  });

  static const defaults = GameSettings(
    soundEnabled: true,
    hapticsEnabled: true,
  );

  final bool soundEnabled;
  final bool hapticsEnabled;

  /// null = follow the device language.
  final AppLanguage? language;

  GameSettings copyWith({
    bool? soundEnabled,
    bool? hapticsEnabled,
    AppLanguage? Function()? language,
  }) => GameSettings(
    soundEnabled: soundEnabled ?? this.soundEnabled,
    hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
    language: language == null ? this.language : language(),
  );

  @override
  bool operator ==(Object other) =>
      other is GameSettings &&
      other.soundEnabled == soundEnabled &&
      other.hapticsEnabled == hapticsEnabled &&
      other.language == language;

  @override
  int get hashCode => Object.hash(soundEnabled, hapticsEnabled, language);
}
