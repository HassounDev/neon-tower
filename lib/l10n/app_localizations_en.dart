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
    final intl.NumberFormat scoreNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String scoreString = scoreNumberFormat.format(score);

    return 'Best $scoreString';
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

  @override
  String get walletTitle => 'Wallet';

  @override
  String get walletCoins => 'Coins';

  @override
  String get walletGems => 'Gems';

  @override
  String get walletHistory => 'History';

  @override
  String get walletEmptyHistory => 'No transactions yet. Play to earn Coins!';

  @override
  String get walletExchange => 'Exchange Gems';

  @override
  String walletExchangeRate(int gems, int coins) {
    final intl.NumberFormat gemsNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String gemsString = gemsNumberFormat.format(gems);
    final intl.NumberFormat coinsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String coinsString = coinsNumberFormat.format(coins);

    return '$gemsString Gems = $coinsString Coins';
  }

  @override
  String get walletLess => 'Fewer Gems';

  @override
  String get walletMore => 'More Gems';

  @override
  String get walletExchangeAction => 'Exchange';

  @override
  String walletExchangeDone(int gems, int coins) {
    final intl.NumberFormat gemsNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String gemsString = gemsNumberFormat.format(gems);
    final intl.NumberFormat coinsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String coinsString = coinsNumberFormat.format(coins);

    return '$gemsString Gems exchanged for $coinsString Coins';
  }

  @override
  String get walletNotEnoughGems => 'Not enough Gems';

  @override
  String walletNotEnough(String currency) {
    return 'Not enough $currency';
  }

  @override
  String get ledgerReward => 'Run reward';

  @override
  String get ledgerDaily => 'Daily reward';

  @override
  String get ledgerMilestone => 'Milestone';

  @override
  String get ledgerPurchase => 'Store purchase';

  @override
  String get ledgerSpend => 'Spent in game';

  @override
  String get ledgerExchange => 'Exchange';

  @override
  String get ledgerRefund => 'Refund';

  @override
  String get ledgerAdjustment => 'Adjustment';

  @override
  String get dailyTitle => 'Daily reward';

  @override
  String get dailyAvailable => 'Daily reward ready';

  @override
  String get dailyExplanation =>
      'Come back every day: day 7 gives Gems. Missing a day restarts at day 1.';

  @override
  String get dailyClaim => 'Claim';

  @override
  String get dailyComeBack => 'Come back tomorrow';

  @override
  String dailyDay(int day) {
    return 'Day $day';
  }

  @override
  String get skinNeon => 'Neon';

  @override
  String get skinSunset => 'Sunset';

  @override
  String get skinIce => 'Ice';

  @override
  String get skinToxic => 'Toxic';

  @override
  String get skinGold => 'Gold';

  @override
  String get skinPrism => 'Prism';

  @override
  String get skinAurora => 'Aurora';

  @override
  String get skinVoid => 'Void';

  @override
  String get lockerExplanation =>
      'Skins change the colours of your tower in every mode. They are purely cosmetic.';

  @override
  String get lockerEquip => 'Equip';

  @override
  String get lockerEquipped => 'Equipped';

  @override
  String get shopBuy => 'Buy';

  @override
  String shopConfirmBuy(String amount, String currency) {
    return 'Buy for $amount $currency?';
  }

  @override
  String shopBought(String item) {
    return '$item unlocked and equipped';
  }

  @override
  String get actionCancel => 'Cancel';

  @override
  String get secondChanceTitle => 'Second Chance?';

  @override
  String get secondChanceExplanation =>
      'Continue this tower once with a new block.';

  @override
  String get secondChanceLevelNote =>
      'A continued run can complete the level with 1 star only.';

  @override
  String get secondChanceInfinityNote =>
      'A continued run cannot set a new best score.';

  @override
  String secondChancePay(String amount, String currency) {
    return 'Continue · $amount $currency';
  }

  @override
  String get secondChanceDecline => 'No thanks';

  @override
  String get shopOffers => 'Special offers';

  @override
  String get shopSkins => 'Skins';

  @override
  String shopPackCoins(String amount) {
    return '$amount Coins';
  }

  @override
  String shopPackGems(String amount) {
    return '$amount Gems';
  }

  @override
  String get shopStarterBundle => 'Starter bundle';

  @override
  String get shopMegaBundle => 'Mega bundle';

  @override
  String get shopPromo => 'Limited offer';

  @override
  String get shopBestValue => 'Best value';

  @override
  String shopIncludesSkin(String skin) {
    return 'Includes the $skin skin';
  }

  @override
  String get shopUnavailable => 'Unavailable';

  @override
  String get shopStoreUnavailable =>
      'Store purchases are not available yet. Everything else in the shop works with Coins and Gems.';

  @override
  String get shopAccountNotice =>
      'Purchased Coins and Gems are credited only after the App Store confirms the payment.';

  @override
  String shopPurchaseCredited(String coins, String gems) {
    return 'Purchase credited: +$coins Coins, +$gems Gems';
  }

  @override
  String get shopPurchasePending => 'Waiting for approval…';

  @override
  String get shopPurchaseAwaiting =>
      'Payment received. It will be credited as soon as it can be verified.';

  @override
  String get shopPurchaseFailed => 'The purchase could not be completed.';

  @override
  String get settingsAccount => 'Account';

  @override
  String get accountTitle => 'Account';

  @override
  String get accountGuest => 'Guest';

  @override
  String get accountGuestExplanation =>
      'Your progress and purchases are tied to this iPhone. Sign in with Apple to keep them if you reinstall the app or change device.';

  @override
  String get accountSignedIn => 'Signed in with Apple';

  @override
  String get accountSignedInExplanation =>
      'Your progress, Coins, Gems and skins are saved in your account. Sign in with Apple on another iPhone to find them there.';

  @override
  String get accountSignInWithApple => 'Sign in with Apple';

  @override
  String get accountLinkFailed =>
      'Sign in with Apple did not work. Please try again later.';

  @override
  String get accountUnavailable =>
      'Accounts are unavailable right now. Check your connection.';

  @override
  String get linkPromptTitle => 'Save your progress';

  @override
  String get linkPromptPurchase =>
      'Thanks for your purchase! Sign in with Apple to keep your Coins and Gems if you reinstall the app or change device.';

  @override
  String get linkPromptLevels =>
      'Great progress! Sign in with Apple to keep it if you reinstall the app or change device.';

  @override
  String get linkPromptLater => 'Not now';

  @override
  String get adsWatchToContinue => 'Watch an ad to continue';

  @override
  String get adsUnavailable => 'Ad unavailable';

  @override
  String get adsNotFinished => 'The ad was not finished: no Second Chance.';

  @override
  String get settingsAdPrivacy => 'Ad privacy choices';

  @override
  String get settingsAdsDiagnostics => 'Ads diagnostics (development)';

  @override
  String secondChanceCounter(int current, int max) {
    return 'Second Chance $current of $max';
  }

  @override
  String get settingsPrivacyPolicy => 'Privacy policy';

  @override
  String settingsLinkFailed(String url) {
    return 'The page could not be opened: $url';
  }

  @override
  String get settingsLicenses => 'Open-source licences';

  @override
  String get accountDelete => 'Delete account';

  @override
  String get accountDeleteTitle => 'Delete your account?';

  @override
  String get accountDeleteBody =>
      'This permanently deletes your account, progress, Coins, Gems and skins, including purchased ones. They cannot be restored or refunded by deleting the account. Purchase records required for accounting are kept without your identity.';

  @override
  String get accountDeleteAppleNote =>
      'Apple will ask you to sign in once more to confirm.';

  @override
  String get accountDeleteCancel => 'Cancel';

  @override
  String get accountDeleteConfirm => 'Delete';

  @override
  String get accountDeleted => 'Your account has been deleted.';

  @override
  String get accountDeletedAppleAccess =>
      'Your account has been deleted. To also remove the app’s access to your Apple ID, open iPhone Settings › your name › Sign in with Apple.';

  @override
  String get accountDeleteFailed =>
      'Your account could not be deleted. Check your connection and try again.';

  @override
  String get accountRestoreTitle => 'Restore your account?';

  @override
  String get accountRestoreBody =>
      'This Apple ID already has a NEON TOWER account. Its progress and purchases will be restored on this iPhone, and what you have here will be added to it. Nothing is lost.';

  @override
  String get accountRestoreConfirm => 'Restore';

  @override
  String get accountRestored => 'Your account has been restored.';

  @override
  String get accountRestorePending =>
      'You are signed in. Restoring your progress and purchases will finish as soon as you are online.';

  @override
  String get accountRestoreFailed =>
      'Your account could not be restored. Nothing has changed. Check your connection and try again.';

  @override
  String get accountSignOut => 'Sign out';

  @override
  String get accountSignOutTitle => 'Sign out?';

  @override
  String get accountSignOutBody =>
      'Your progress, Coins, Gems and skins stay saved in your account. This iPhone starts again as a new guest. Sign in with Apple to get everything back.';

  @override
  String get accountSignedOut => 'You are signed out.';

  @override
  String get accountSignOutOffline =>
      'Your latest progress could not be saved, so you are still signed in. Check your connection and try again.';

  @override
  String get accountSignOutUnsavedTitle => 'Not everything is saved yet';

  @override
  String get accountSignOutUnsavedBody =>
      'Some of the Coins, Gems or skins on this iPhone are not saved in your account yet. If you sign out now, they will be lost.';

  @override
  String get accountSignOutAnyway => 'Sign out anyway';
}
