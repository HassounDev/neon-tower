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

  @override
  String get gameTapToStart => 'Touchez pour commencer';

  @override
  String get gamePerfect => 'Parfait';

  @override
  String gamePerfectCombo(int combo) {
    return 'Parfait ×$combo';
  }

  @override
  String gameBest(int score) {
    final intl.NumberFormat scoreNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String scoreString = scoreNumberFormat.format(score);

    return 'Record $scoreString';
  }

  @override
  String get gamePause => 'Pause';

  @override
  String get gamePaused => 'Pause';

  @override
  String get gameResume => 'Reprendre';

  @override
  String get gameQuit => 'Quitter';

  @override
  String get worldNeonCity => 'Néon City';

  @override
  String get worldLaserHarbor => 'Port Laser';

  @override
  String get worldQuantumCore => 'Cœur Quantique';

  @override
  String levelLabel(int number) {
    return 'Niveau $number';
  }

  @override
  String levelTileLabel(String world, int number, int stars) {
    return '$world, niveau $number, $stars étoiles';
  }

  @override
  String levelTileLocked(String world, int number) {
    return '$world, niveau $number, verrouillé';
  }

  @override
  String get levelComplete => 'Niveau terminé';

  @override
  String get levelFailed => 'La tour s’est effondrée';

  @override
  String get levelNext => 'Niveau suivant';

  @override
  String get levelStarGoals => 'Parfaits pour 2★ · 3★';

  @override
  String get resultHeight => 'Hauteur';

  @override
  String get resultScore => 'Score';

  @override
  String get resultPerfects => 'Parfaits';

  @override
  String get resultNewBest => 'Nouveau record !';

  @override
  String get infinityRunOver => 'Partie terminée';

  @override
  String get resultBestCombo => 'Meilleur combo';

  @override
  String get resultBest => 'Record';

  @override
  String get actionPlayAgain => 'Rejouer';

  @override
  String get actionHome => 'Accueil';

  @override
  String get profileBestScore => 'Record en mode Infini';

  @override
  String get profileStars => 'Étoiles';

  @override
  String get profileLevelsCompleted => 'Niveaux terminés';

  @override
  String get profileRuns => 'Parties jouées';

  @override
  String get profileBlocks => 'Blocs empilés';

  @override
  String get profilePerfects => 'Poses parfaites';

  @override
  String get profilePerfectRate => 'Taux de parfaits';

  @override
  String get profilePlayTime => 'Temps de jeu';

  @override
  String profilePlayTimeValue(int hours, int minutes) {
    return '$hours h $minutes min';
  }

  @override
  String get walletTitle => 'Portefeuille';

  @override
  String get walletCoins => 'Pièces';

  @override
  String get walletGems => 'Gemmes';

  @override
  String get walletHistory => 'Historique';

  @override
  String get walletEmptyHistory =>
      'Aucune transaction. Jouez pour gagner des pièces !';

  @override
  String get walletExchange => 'Échanger des gemmes';

  @override
  String walletExchangeRate(int gems, int coins) {
    final intl.NumberFormat gemsNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String gemsString = gemsNumberFormat.format(gems);
    final intl.NumberFormat coinsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String coinsString = coinsNumberFormat.format(coins);

    return '$gemsString gemmes = $coinsString pièces';
  }

  @override
  String get walletLess => 'Moins de gemmes';

  @override
  String get walletMore => 'Plus de gemmes';

  @override
  String get walletExchangeAction => 'Échanger';

  @override
  String walletExchangeDone(int gems, int coins) {
    final intl.NumberFormat gemsNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String gemsString = gemsNumberFormat.format(gems);
    final intl.NumberFormat coinsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String coinsString = coinsNumberFormat.format(coins);

    return '$gemsString gemmes échangées contre $coinsString pièces';
  }

  @override
  String get walletNotEnoughGems => 'Pas assez de gemmes';

  @override
  String walletNotEnough(String currency) {
    return 'Pas assez de $currency';
  }

  @override
  String get ledgerReward => 'Gain de partie';

  @override
  String get ledgerDaily => 'Récompense du jour';

  @override
  String get ledgerMilestone => 'Palier';

  @override
  String get ledgerPurchase => 'Achat en boutique';

  @override
  String get ledgerSpend => 'Dépense en jeu';

  @override
  String get ledgerExchange => 'Échange';

  @override
  String get ledgerRefund => 'Remboursement';

  @override
  String get ledgerAdjustment => 'Ajustement';

  @override
  String get dailyTitle => 'Récompense du jour';

  @override
  String get dailyAvailable => 'Récompense du jour disponible';

  @override
  String get dailyExplanation =>
      'Revenez chaque jour : le jour 7 donne des gemmes. Un jour manqué fait recommencer au jour 1.';

  @override
  String get dailyClaim => 'Récupérer';

  @override
  String get dailyComeBack => 'Revenez demain';

  @override
  String dailyDay(int day) {
    return 'Jour $day';
  }

  @override
  String get skinNeon => 'Néon';

  @override
  String get skinSunset => 'Crépuscule';

  @override
  String get skinIce => 'Glace';

  @override
  String get skinToxic => 'Toxique';

  @override
  String get skinGold => 'Or';

  @override
  String get skinPrism => 'Prisme';

  @override
  String get skinAurora => 'Aurore';

  @override
  String get skinVoid => 'Néant';

  @override
  String get lockerExplanation =>
      'Les skins changent les couleurs de votre tour dans tous les modes. Ils sont purement esthétiques.';

  @override
  String get lockerEquip => 'Équiper';

  @override
  String get lockerEquipped => 'Équipé';

  @override
  String get shopBuy => 'Acheter';

  @override
  String shopConfirmBuy(String amount, String currency) {
    return 'Acheter pour $amount $currency ?';
  }

  @override
  String shopBought(String item) {
    return '$item débloqué et équipé';
  }

  @override
  String get actionCancel => 'Annuler';

  @override
  String get secondChanceTitle => 'Seconde chance ?';

  @override
  String get secondChanceExplanation =>
      'Continuez cette tour une fois avec un nouveau bloc.';

  @override
  String get secondChanceLevelNote =>
      'Une partie continuée ne peut terminer le niveau qu’avec 1 étoile.';

  @override
  String get secondChanceInfinityNote =>
      'Une partie continuée ne peut pas établir de nouveau record.';

  @override
  String secondChancePay(String amount, String currency) {
    return 'Continuer · $amount $currency';
  }

  @override
  String get secondChanceDecline => 'Non merci';

  @override
  String get shopOffers => 'Offres spéciales';

  @override
  String get shopSkins => 'Skins';

  @override
  String shopPackCoins(String amount) {
    return '$amount pièces';
  }

  @override
  String shopPackGems(String amount) {
    return '$amount gemmes';
  }

  @override
  String get shopStarterBundle => 'Pack de départ';

  @override
  String get shopMegaBundle => 'Méga pack';

  @override
  String get shopPromo => 'Offre limitée';

  @override
  String get shopBestValue => 'Meilleure offre';

  @override
  String shopIncludesSkin(String skin) {
    return 'Inclut le skin $skin';
  }

  @override
  String get shopUnavailable => 'Indisponible';

  @override
  String get shopStoreUnavailable =>
      'Les achats intégrés ne sont pas encore disponibles. Le reste de la boutique fonctionne avec les pièces et les gemmes.';

  @override
  String get shopAccountNotice =>
      'Les pièces et gemmes achetées ne sont créditées qu’après confirmation du paiement par l’App Store.';

  @override
  String shopPurchaseCredited(String coins, String gems) {
    return 'Achat crédité : +$coins pièces, +$gems gemmes';
  }

  @override
  String get shopPurchasePending => 'En attente d’approbation…';

  @override
  String get shopPurchaseAwaiting =>
      'Paiement reçu. Il sera crédité dès qu’il pourra être vérifié.';

  @override
  String get shopPurchaseFailed => 'L’achat n’a pas pu aboutir.';

  @override
  String get settingsAccount => 'Compte';

  @override
  String get accountTitle => 'Compte';

  @override
  String get accountGuest => 'Invité';

  @override
  String get accountGuestExplanation =>
      'Votre progression et vos achats sont liés à cet iPhone. Connectez-vous avec Apple pour les conserver si vous réinstallez l’app ou changez d’appareil.';

  @override
  String get accountSignedIn => 'Connecté avec Apple';

  @override
  String get accountSignedInExplanation =>
      'Votre progression, vos pièces, vos gemmes et vos skins sont enregistrés dans votre compte. Connectez-vous avec Apple sur un autre iPhone pour les y retrouver.';

  @override
  String get accountSignInWithApple => 'Se connecter avec Apple';

  @override
  String get accountLinkFailed =>
      'La connexion avec Apple a échoué. Réessayez plus tard.';

  @override
  String get accountUnavailable =>
      'Les comptes sont indisponibles pour le moment. Vérifiez votre connexion.';

  @override
  String get linkPromptTitle => 'Sauvegardez votre progression';

  @override
  String get linkPromptPurchase =>
      'Merci pour votre achat ! Connectez-vous avec Apple pour conserver vos pièces et gemmes si vous réinstallez l’app ou changez d’appareil.';

  @override
  String get linkPromptLevels =>
      'Belle progression ! Connectez-vous avec Apple pour la conserver si vous réinstallez l’app ou changez d’appareil.';

  @override
  String get linkPromptLater => 'Plus tard';

  @override
  String get adsWatchToContinue => 'Regarder une pub pour continuer';

  @override
  String get adsUnavailable => 'Publicité indisponible';

  @override
  String get adsNotFinished =>
      'La publicité n’a pas été terminée : pas de seconde chance.';

  @override
  String get settingsAdPrivacy => 'Choix de confidentialité publicitaire';

  @override
  String get settingsAdsDiagnostics =>
      'Diagnostic des publicités (développement)';

  @override
  String secondChanceCounter(int current, int max) {
    return 'Seconde chance $current sur $max';
  }

  @override
  String get settingsPrivacyPolicy => 'Politique de confidentialité';

  @override
  String settingsLinkFailed(String url) {
    return 'Impossible d’ouvrir la page : $url';
  }

  @override
  String get settingsLicenses => 'Licences open source';

  @override
  String get accountDelete => 'Supprimer le compte';

  @override
  String get accountDeleteTitle => 'Supprimer votre compte ?';

  @override
  String get accountDeleteBody =>
      'Votre compte, votre progression, vos pièces, vos gemmes et vos skins, y compris achetés, seront définitivement supprimés. Ils ne pourront être ni restaurés ni remboursés par cette suppression. Les traces d’achat nécessaires à la comptabilité sont conservées sans votre identité.';

  @override
  String get accountDeleteAppleNote =>
      'Apple vous demandera de vous connecter une dernière fois pour confirmer.';

  @override
  String get accountDeleteCancel => 'Annuler';

  @override
  String get accountDeleteConfirm => 'Supprimer';

  @override
  String get accountDeleted => 'Votre compte a été supprimé.';

  @override
  String get accountDeletedAppleAccess =>
      'Votre compte a été supprimé. Pour retirer aussi l’accès de l’app à votre identifiant Apple, ouvrez Réglages › votre nom › Se connecter avec Apple.';

  @override
  String get accountDeleteFailed =>
      'Votre compte n’a pas pu être supprimé. Vérifiez votre connexion et réessayez.';

  @override
  String get accountRestoreTitle => 'Restaurer votre compte ?';

  @override
  String get accountRestoreBody =>
      'Cet identifiant Apple possède déjà un compte NEON TOWER. Sa progression et ses achats seront restaurés sur cet iPhone, et ce que vous avez ici y sera ajouté. Rien n’est perdu.';

  @override
  String get accountRestoreConfirm => 'Restaurer';

  @override
  String get accountRestored => 'Votre compte a été restauré.';

  @override
  String get accountRestorePending =>
      'Vous êtes connecté. La restauration de votre progression et de vos achats se terminera dès que vous serez en ligne.';

  @override
  String get accountRestoreFailed =>
      'Votre compte n’a pas pu être restauré. Rien n’a changé. Vérifiez votre connexion et réessayez.';

  @override
  String get accountSignOut => 'Se déconnecter';

  @override
  String get accountSignOutTitle => 'Se déconnecter ?';

  @override
  String get accountSignOutBody =>
      'Votre progression, vos pièces, vos gemmes et vos skins restent enregistrés dans votre compte. Cet iPhone repart comme un nouvel invité. Connectez-vous avec Apple pour tout retrouver.';

  @override
  String get accountSignedOut => 'Vous êtes déconnecté.';

  @override
  String get accountSignOutOffline =>
      'Votre progression récente n’a pas pu être enregistrée : vous êtes toujours connecté. Vérifiez votre connexion et réessayez.';

  @override
  String get accountSignOutUnsavedTitle => 'Tout n’est pas encore enregistré';

  @override
  String get accountSignOutUnsavedBody =>
      'Une partie des pièces, gemmes ou skins de cet iPhone n’est pas encore enregistrée dans votre compte. Si vous vous déconnectez maintenant, elle sera perdue.';

  @override
  String get accountSignOutAnyway => 'Se déconnecter quand même';
}
