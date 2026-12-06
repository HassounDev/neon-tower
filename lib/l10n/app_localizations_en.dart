// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'NEON TOWER';

  @override
  String get homeTagline => 'Stack. Glow. Climb.';

  @override
  String get homePlay => 'Play';

  @override
  String get homeLevels => 'Levels';

  @override
  String get homeShop => 'Shop';

  @override
  String get homeMissions => 'Missions';

  @override
  String get homeInventory => 'Inventory';

  @override
  String get homeProfile => 'Profile';

  @override
  String get homeSettings => 'Settings';

  @override
  String get modeInfinity => 'Infinity';

  @override
  String get comingSoonTitle => 'Coming soon';

  @override
  String get comingSoonMessage =>
      'This floor of the tower is still under construction.';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsSound => 'Sound effects';

  @override
  String get settingsHaptics => 'Haptics';

  @override
  String get settingsLanguage => 'Language';

  @override
  String get settingsLanguageSystem => 'System';

  @override
  String get stateLoading => 'Loading…';

  @override
  String get stateErrorTitle => 'Something went wrong';

  @override
  String get actionRetry => 'Retry';

  @override
  String get gameTapToStart => 'Tap to start';

  @override
  String get gamePerfect => 'Perfect';

  @override
  String gamePerfectCombo(int combo) {
    return 'Perfect ×$combo';
  }

  @override
  String gameBest(int score) {
    return 'Best $score';
  }

  @override
  String get gamePause => 'Pause';

  @override
  String get gamePaused => 'Paused';

  @override
  String get gameResume => 'Resume';

  @override
  String get gameQuit => 'Quit';

  @override
  String get worldNeonCity => 'Neon City';

  @override
  String get worldLaserHarbor => 'Laser Harbor';

  @override
  String get worldQuantumCore => 'Quantum Core';

  @override
  String levelLabel(int number) {
    return 'Level $number';
  }

  @override
  String levelTileLabel(String world, int number, int stars) {
    return '$world, level $number, $stars stars';
  }

  @override
  String levelTileLocked(String world, int number) {
    return '$world, level $number, locked';
  }

  @override
  String get levelComplete => 'Level complete';

  @override
  String get levelFailed => 'Tower collapsed';

  @override
  String get levelNext => 'Next level';

  @override
  String get levelStarGoals => 'Perfects for 2★ · 3★';

  @override
  String get resultHeight => 'Height';

  @override
  String get resultScore => 'Score';

  @override
  String get resultPerfects => 'Perfects';

  @override
  String get resultNewBest => 'New best!';

  @override
  String get infinityRunOver => 'Run over';

  @override
  String get resultBestCombo => 'Best combo';

  @override
  String get resultBest => 'Best';

  @override
  String get actionPlayAgain => 'Play again';

  @override
  String get actionHome => 'Home';

  @override
  String get profileBestScore => 'Best Infinity score';

  @override
  String get profileStars => 'Stars';

  @override
  String get profileLevelsCompleted => 'Levels completed';

  @override
  String get profileRuns => 'Runs played';

  @override
  String get profileBlocks => 'Blocks stacked';

  @override
  String get profilePerfects => 'Perfect drops';

  @override
  String get profilePerfectRate => 'Perfect rate';

  @override
  String get profilePlayTime => 'Play time';

  @override
  String profilePlayTimeValue(int hours, int minutes) {
    return '$hours h $minutes min';
  }
}
