// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get appTitle => 'NEON TOWER';

  @override
  String get homeTagline => 'Empile. Brille. Grimpe.';

  @override
  String get homePlay => 'Jouer';

  @override
  String get homeLevels => 'Niveaux';

  @override
  String get homeShop => 'Boutique';

  @override
  String get homeMissions => 'Missions';

  @override
  String get homeInventory => 'Inventaire';

  @override
  String get homeProfile => 'Profil';

  @override
  String get homeSettings => 'Réglages';

  @override
  String get modeInfinity => 'Infini';

  @override
  String get comingSoonTitle => 'Bientôt disponible';

  @override
  String get comingSoonMessage =>
      'Cet étage de la tour est encore en construction.';

  @override
  String get settingsTitle => 'Réglages';

  @override
  String get settingsSound => 'Effets sonores';

  @override
  String get settingsHaptics => 'Vibrations';

  @override
  String get settingsLanguage => 'Langue';

  @override
  String get settingsLanguageSystem => 'Système';

  @override
  String get stateLoading => 'Chargement…';

  @override
  String get stateErrorTitle => 'Une erreur est survenue';

  @override
  String get actionRetry => 'Réessayer';
}
