import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_fr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('fr'),
  ];

  /// Game name. Kept in Latin capitals in every language.
  ///
  /// In en, this message translates to:
  /// **'NEON TOWER'**
  String get appTitle;

  /// Short slogan under the title on the home screen.
  ///
  /// In en, this message translates to:
  /// **'Stack. Glow. Climb.'**
  String get homeTagline;

  /// Main button: starts an Infinity run.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get homePlay;

  /// Button opening the level map.
  ///
  /// In en, this message translates to:
  /// **'Levels'**
  String get homeLevels;

  /// Button opening the shop.
  ///
  /// In en, this message translates to:
  /// **'Shop'**
  String get homeShop;

  /// Button opening daily and weekly missions.
  ///
  /// In en, this message translates to:
  /// **'Missions'**
  String get homeMissions;

  /// Button opening owned skins and boosters.
  ///
  /// In en, this message translates to:
  /// **'Inventory'**
  String get homeInventory;

  /// Button opening player statistics.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get homeProfile;

  /// Tooltip / label of the settings button.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get homeSettings;

  /// Name of the endless game mode.
  ///
  /// In en, this message translates to:
  /// **'Infinity'**
  String get modeInfinity;

  /// Title of a screen that is not built yet.
  ///
  /// In en, this message translates to:
  /// **'Coming soon'**
  String get comingSoonTitle;

  /// Message of a screen that is not built yet.
  ///
  /// In en, this message translates to:
  /// **'This floor of the tower is still under construction.'**
  String get comingSoonMessage;

  /// Settings screen title.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// Switch: game sound effects on/off.
  ///
  /// In en, this message translates to:
  /// **'Sound effects'**
  String get settingsSound;

  /// Switch: vibration feedback on/off.
  ///
  /// In en, this message translates to:
  /// **'Haptics'**
  String get settingsHaptics;

  /// Section title: app language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get settingsLanguage;

  /// Language option: follow the device language.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get settingsLanguageSystem;

  /// Shown while content loads.
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get stateLoading;

  /// Title of a generic error state.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong'**
  String get stateErrorTitle;

  /// Button: try the failed action again.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get actionRetry;

  /// Prompt before the first tap of a run.
  ///
  /// In en, this message translates to:
  /// **'Tap to start'**
  String get gameTapToStart;

  /// Pop-up when a block lands exactly on the one below.
  ///
  /// In en, this message translates to:
  /// **'Perfect'**
  String get gamePerfect;

  /// Pop-up for consecutive perfect drops.
  ///
  /// In en, this message translates to:
  /// **'Perfect ×{combo}'**
  String gamePerfectCombo(int combo);

  /// Best Infinity score, under the current score.
  ///
  /// In en, this message translates to:
  /// **'Best {score}'**
  String gameBest(int score);

  /// Tooltip of the pause button.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get gamePause;

  /// Title of the pause overlay.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get gamePaused;

  /// Button: continue the paused run.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get gameResume;

  /// Button: leave the run.
  ///
  /// In en, this message translates to:
  /// **'Quit'**
  String get gameQuit;

  /// Name of world 1.
  ///
  /// In en, this message translates to:
  /// **'Neon City'**
  String get worldNeonCity;

  /// Name of world 2.
  ///
  /// In en, this message translates to:
  /// **'Laser Harbor'**
  String get worldLaserHarbor;

  /// Name of world 3.
  ///
  /// In en, this message translates to:
  /// **'Quantum Core'**
  String get worldQuantumCore;

  /// Level number shown during play.
  ///
  /// In en, this message translates to:
  /// **'Level {number}'**
  String levelLabel(int number);

  /// Screen-reader label of an unlocked level tile.
  ///
  /// In en, this message translates to:
  /// **'{world}, level {number}, {stars} stars'**
  String levelTileLabel(String world, int number, int stars);

  /// Screen-reader label of a locked level tile.
  ///
  /// In en, this message translates to:
  /// **'{world}, level {number}, locked'**
  String levelTileLocked(String world, int number);

  /// Result title when the target height is reached.
  ///
  /// In en, this message translates to:
  /// **'Level complete'**
  String get levelComplete;

  /// Result title when a block misses the tower.
  ///
  /// In en, this message translates to:
  /// **'Tower collapsed'**
  String get levelFailed;

  /// Button: play the following level.
  ///
  /// In en, this message translates to:
  /// **'Next level'**
  String get levelNext;

  /// Result line: perfect drops needed for two and three stars.
  ///
  /// In en, this message translates to:
  /// **'Perfects for 2★ · 3★'**
  String get levelStarGoals;

  /// Result line: blocks placed.
  ///
  /// In en, this message translates to:
  /// **'Height'**
  String get resultHeight;

  /// Result line: points of the run.
  ///
  /// In en, this message translates to:
  /// **'Score'**
  String get resultScore;

  /// Result line: perfect drops.
  ///
  /// In en, this message translates to:
  /// **'Perfects'**
  String get resultPerfects;

  /// Badge when a result beats the saved one.
  ///
  /// In en, this message translates to:
  /// **'New best!'**
  String get resultNewBest;

  /// Result title at the end of an Infinity run.
  ///
  /// In en, this message translates to:
  /// **'Run over'**
  String get infinityRunOver;

  /// Longest chain of consecutive perfect drops.
  ///
  /// In en, this message translates to:
  /// **'Best combo'**
  String get resultBestCombo;

  /// Result line: best Infinity score.
  ///
  /// In en, this message translates to:
  /// **'Best'**
  String get resultBest;

  /// Button: start a new run.
  ///
  /// In en, this message translates to:
  /// **'Play again'**
  String get actionPlayAgain;

  /// Button: back to the main menu.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get actionHome;

  /// Profile statistic.
  ///
  /// In en, this message translates to:
  /// **'Best Infinity score'**
  String get profileBestScore;

  /// Profile statistic: stars earned in levels.
  ///
  /// In en, this message translates to:
  /// **'Stars'**
  String get profileStars;

  /// Profile statistic.
  ///
  /// In en, this message translates to:
  /// **'Levels completed'**
  String get profileLevelsCompleted;

  /// Profile statistic: finished runs in all modes.
  ///
  /// In en, this message translates to:
  /// **'Runs played'**
  String get profileRuns;

  /// Profile statistic.
  ///
  /// In en, this message translates to:
  /// **'Blocks stacked'**
  String get profileBlocks;

  /// Profile statistic.
  ///
  /// In en, this message translates to:
  /// **'Perfect drops'**
  String get profilePerfects;

  /// Profile statistic: share of perfect drops.
  ///
  /// In en, this message translates to:
  /// **'Perfect rate'**
  String get profilePerfectRate;

  /// Profile statistic.
  ///
  /// In en, this message translates to:
  /// **'Play time'**
  String get profilePlayTime;

  /// Play time value.
  ///
  /// In en, this message translates to:
  /// **'{hours} h {minutes} min'**
  String profilePlayTimeValue(int hours, int minutes);

  /// Wallet screen title / balance button label.
  ///
  /// In en, this message translates to:
  /// **'Wallet'**
  String get walletTitle;

  /// Soft currency name.
  ///
  /// In en, this message translates to:
  /// **'Coins'**
  String get walletCoins;

  /// Premium currency name.
  ///
  /// In en, this message translates to:
  /// **'Gems'**
  String get walletGems;

  /// Section: list of wallet transactions.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get walletHistory;

  /// Empty wallet history.
  ///
  /// In en, this message translates to:
  /// **'No transactions yet. Play to earn Coins!'**
  String get walletEmptyHistory;

  /// Title of the Gems to Coins exchange card.
  ///
  /// In en, this message translates to:
  /// **'Exchange Gems'**
  String get walletExchange;

  /// Current exchange rate.
  ///
  /// In en, this message translates to:
  /// **'{gems} Gems = {coins} Coins'**
  String walletExchangeRate(int gems, int coins);

  /// Tooltip: decrease the Gems to exchange.
  ///
  /// In en, this message translates to:
  /// **'Fewer Gems'**
  String get walletLess;

  /// Tooltip: increase the Gems to exchange.
  ///
  /// In en, this message translates to:
  /// **'More Gems'**
  String get walletMore;

  /// Button: confirm the exchange.
  ///
  /// In en, this message translates to:
  /// **'Exchange'**
  String get walletExchangeAction;

  /// Confirmation after an exchange.
  ///
  /// In en, this message translates to:
  /// **'{gems} Gems exchanged for {coins} Coins'**
  String walletExchangeDone(int gems, int coins);

  /// Error: the exchange needs more Gems.
  ///
  /// In en, this message translates to:
  /// **'Not enough Gems'**
  String get walletNotEnoughGems;

  /// Error: a purchase needs more of a currency.
  ///
  /// In en, this message translates to:
  /// **'Not enough {currency}'**
  String walletNotEnough(String currency);

  /// History line: Coins earned in a run or level.
  ///
  /// In en, this message translates to:
  /// **'Run reward'**
  String get ledgerReward;

  /// History line.
  ///
  /// In en, this message translates to:
  /// **'Daily reward'**
  String get ledgerDaily;

  /// History line.
  ///
  /// In en, this message translates to:
  /// **'Milestone'**
  String get ledgerMilestone;

  /// History line: currency bought with real money.
  ///
  /// In en, this message translates to:
  /// **'Store purchase'**
  String get ledgerPurchase;

  /// History line: skin, Second Chance…
  ///
  /// In en, this message translates to:
  /// **'Spent in game'**
  String get ledgerSpend;

  /// History line: Gems exchanged for Coins.
  ///
  /// In en, this message translates to:
  /// **'Exchange'**
  String get ledgerExchange;

  /// History line: refunded purchase reversed.
  ///
  /// In en, this message translates to:
  /// **'Refund'**
  String get ledgerRefund;

  /// History line: correction.
  ///
  /// In en, this message translates to:
  /// **'Adjustment'**
  String get ledgerAdjustment;

  /// Daily reward sheet title / button tooltip.
  ///
  /// In en, this message translates to:
  /// **'Daily reward'**
  String get dailyTitle;

  /// Tooltip when today's reward can be claimed.
  ///
  /// In en, this message translates to:
  /// **'Daily reward ready'**
  String get dailyAvailable;

  /// Daily reward rules.
  ///
  /// In en, this message translates to:
  /// **'Come back every day: day 7 gives Gems. Missing a day restarts at day 1.'**
  String get dailyExplanation;

  /// Button: collect today's reward.
  ///
  /// In en, this message translates to:
  /// **'Claim'**
  String get dailyClaim;

  /// Disabled button once today's reward is collected.
  ///
  /// In en, this message translates to:
  /// **'Come back tomorrow'**
  String get dailyComeBack;

  /// Day of the 7-day cycle.
  ///
  /// In en, this message translates to:
  /// **'Day {day}'**
  String dailyDay(int day);

  /// Default skin name.
  ///
  /// In en, this message translates to:
  /// **'Neon'**
  String get skinNeon;

  /// Skin name.
  ///
  /// In en, this message translates to:
  /// **'Sunset'**
  String get skinSunset;

  /// Skin name.
  ///
  /// In en, this message translates to:
  /// **'Ice'**
  String get skinIce;

  /// Skin name.
  ///
  /// In en, this message translates to:
  /// **'Toxic'**
  String get skinToxic;

  /// Skin name.
  ///
  /// In en, this message translates to:
  /// **'Gold'**
  String get skinGold;

  /// Premium skin name.
  ///
  /// In en, this message translates to:
  /// **'Prism'**
  String get skinPrism;

  /// Premium skin name.
  ///
  /// In en, this message translates to:
  /// **'Aurora'**
  String get skinAurora;

  /// Premium skin name.
  ///
  /// In en, this message translates to:
  /// **'Void'**
  String get skinVoid;

  /// Locker intro text.
  ///
  /// In en, this message translates to:
  /// **'Skins change the colours of your tower in every mode. They are purely cosmetic.'**
  String get lockerExplanation;

  /// Button: use this owned skin.
  ///
  /// In en, this message translates to:
  /// **'Equip'**
  String get lockerEquip;

  /// The skin in use.
  ///
  /// In en, this message translates to:
  /// **'Equipped'**
  String get lockerEquipped;

  /// Button: confirm buying an item.
  ///
  /// In en, this message translates to:
  /// **'Buy'**
  String get shopBuy;

  /// Purchase confirmation with virtual currency.
  ///
  /// In en, this message translates to:
  /// **'Buy for {amount} {currency}?'**
  String shopConfirmBuy(String amount, String currency);

  /// After buying a skin.
  ///
  /// In en, this message translates to:
  /// **'{item} unlocked and equipped'**
  String shopBought(String item);

  /// Generic cancel button.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get actionCancel;

  /// Offer after a miss.
  ///
  /// In en, this message translates to:
  /// **'Second Chance?'**
  String get secondChanceTitle;

  /// What Second Chance does.
  ///
  /// In en, this message translates to:
  /// **'Continue this tower once with a new block.'**
  String get secondChanceExplanation;

  /// Fairness limit in levels.
  ///
  /// In en, this message translates to:
  /// **'A continued run can complete the level with 1 star only.'**
  String get secondChanceLevelNote;

  /// Fairness limit in Infinity Mode.
  ///
  /// In en, this message translates to:
  /// **'A continued run cannot set a new best score.'**
  String get secondChanceInfinityNote;

  /// Button: pay to continue.
  ///
  /// In en, this message translates to:
  /// **'Continue · {amount} {currency}'**
  String secondChancePay(String amount, String currency);

  /// Button: show the result instead.
  ///
  /// In en, this message translates to:
  /// **'No thanks'**
  String get secondChanceDecline;

  /// Shop section: bundles and promotions.
  ///
  /// In en, this message translates to:
  /// **'Special offers'**
  String get shopOffers;

  /// Shop section: tower skins.
  ///
  /// In en, this message translates to:
  /// **'Skins'**
  String get shopSkins;

  /// Coins pack title.
  ///
  /// In en, this message translates to:
  /// **'{amount} Coins'**
  String shopPackCoins(String amount);

  /// Gems pack title.
  ///
  /// In en, this message translates to:
  /// **'{amount} Gems'**
  String shopPackGems(String amount);

  /// One-time bundle title.
  ///
  /// In en, this message translates to:
  /// **'Starter bundle'**
  String get shopStarterBundle;

  /// Large bundle title.
  ///
  /// In en, this message translates to:
  /// **'Mega bundle'**
  String get shopMegaBundle;

  /// Promotional pack title.
  ///
  /// In en, this message translates to:
  /// **'Limited offer'**
  String get shopPromo;

  /// Highlight badge on a pack.
  ///
  /// In en, this message translates to:
  /// **'Best value'**
  String get shopBestValue;

  /// Bundle content line.
  ///
  /// In en, this message translates to:
  /// **'Includes the {skin} skin'**
  String shopIncludesSkin(String skin);

  /// Price button when a pack cannot be bought now.
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get shopUnavailable;

  /// Notice while purchases cannot be verified.
  ///
  /// In en, this message translates to:
  /// **'Store purchases are not available yet. Everything else in the shop works with Coins and Gems.'**
  String get shopStoreUnavailable;

  /// Footer explaining server verification.
  ///
  /// In en, this message translates to:
  /// **'Purchased Coins and Gems are credited only after the App Store confirms the payment.'**
  String get shopAccountNotice;

  /// After a verified purchase.
  ///
  /// In en, this message translates to:
  /// **'Purchase credited: +{coins} Coins, +{gems} Gems'**
  String shopPurchaseCredited(String coins, String gems);

  /// Ask to Buy / pending payment.
  ///
  /// In en, this message translates to:
  /// **'Waiting for approval…'**
  String get shopPurchasePending;

  /// Paid but verification deferred.
  ///
  /// In en, this message translates to:
  /// **'Payment received. It will be credited as soon as it can be verified.'**
  String get shopPurchaseAwaiting;

  /// Purchase error.
  ///
  /// In en, this message translates to:
  /// **'The purchase could not be completed.'**
  String get shopPurchaseFailed;

  /// Settings entry for the player account.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get settingsAccount;

  /// Title of the Account screen.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get accountTitle;

  /// Status of an account not linked to Apple.
  ///
  /// In en, this message translates to:
  /// **'Guest'**
  String get accountGuest;

  /// Explains why a guest should sign in.
  ///
  /// In en, this message translates to:
  /// **'Your progress and purchases are tied to this iPhone. Sign in with Apple to keep them if you reinstall the app or change device.'**
  String get accountGuestExplanation;

  /// Status of an account linked to Apple.
  ///
  /// In en, this message translates to:
  /// **'Signed in with Apple'**
  String get accountSignedIn;

  /// Shown when the account is linked.
  ///
  /// In en, this message translates to:
  /// **'Your progress, Coins, Gems and skins are saved in your account. Sign in with Apple on another iPhone to find them there.'**
  String get accountSignedInExplanation;

  /// Label of the Sign in with Apple button (Apple's wording).
  ///
  /// In en, this message translates to:
  /// **'Sign in with Apple'**
  String get accountSignInWithApple;

  /// Error when linking fails.
  ///
  /// In en, this message translates to:
  /// **'Sign in with Apple did not work. Please try again later.'**
  String get accountLinkFailed;

  /// No backend / offline.
  ///
  /// In en, this message translates to:
  /// **'Accounts are unavailable right now. Check your connection.'**
  String get accountUnavailable;

  /// Title of the sign-in suggestion.
  ///
  /// In en, this message translates to:
  /// **'Save your progress'**
  String get linkPromptTitle;

  /// Suggestion after the first purchase.
  ///
  /// In en, this message translates to:
  /// **'Thanks for your purchase! Sign in with Apple to keep your Coins and Gems if you reinstall the app or change device.'**
  String get linkPromptPurchase;

  /// Suggestion after 10 completed levels.
  ///
  /// In en, this message translates to:
  /// **'Great progress! Sign in with Apple to keep it if you reinstall the app or change device.'**
  String get linkPromptLevels;

  /// Dismisses the sign-in suggestion.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get linkPromptLater;

  /// Second Chance option: watch a rewarded ad to continue the run.
  ///
  /// In en, this message translates to:
  /// **'Watch an ad to continue'**
  String get adsWatchToContinue;

  /// Second Chance option when no rewarded ad is ready.
  ///
  /// In en, this message translates to:
  /// **'Ad unavailable'**
  String get adsUnavailable;

  /// Shown when the rewarded ad was closed before its reward.
  ///
  /// In en, this message translates to:
  /// **'The ad was not finished: no Second Chance.'**
  String get adsNotFinished;

  /// Settings entry opening Google's ad privacy options form.
  ///
  /// In en, this message translates to:
  /// **'Ad privacy choices'**
  String get settingsAdPrivacy;

  /// Developer-only settings entry for the ads diagnostics.
  ///
  /// In en, this message translates to:
  /// **'Ads diagnostics (development)'**
  String get settingsAdsDiagnostics;

  /// Which Second Chance of the run this is (up to 3).
  ///
  /// In en, this message translates to:
  /// **'Second Chance {current} of {max}'**
  String secondChanceCounter(int current, int max);

  /// Settings entry opening the privacy policy web page.
  ///
  /// In en, this message translates to:
  /// **'Privacy policy'**
  String get settingsPrivacyPolicy;

  /// Shown when a web page could not be opened.
  ///
  /// In en, this message translates to:
  /// **'The page could not be opened: {url}'**
  String settingsLinkFailed(String url);

  /// Settings entry showing the licences of the packages used.
  ///
  /// In en, this message translates to:
  /// **'Open-source licences'**
  String get settingsLicenses;

  /// Button that starts the account deletion.
  ///
  /// In en, this message translates to:
  /// **'Delete account'**
  String get accountDelete;

  /// Title of the deletion confirmation.
  ///
  /// In en, this message translates to:
  /// **'Delete your account?'**
  String get accountDeleteTitle;

  /// Consequences of deleting the account.
  ///
  /// In en, this message translates to:
  /// **'This permanently deletes your account, progress, Coins, Gems and skins, including purchased ones. They cannot be restored or refunded by deleting the account. Purchase records required for accounting are kept without your identity.'**
  String get accountDeleteBody;

  /// Added to the confirmation for accounts linked to Apple.
  ///
  /// In en, this message translates to:
  /// **'Apple will ask you to sign in once more to confirm.'**
  String get accountDeleteAppleNote;

  /// Closes the deletion confirmation.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get accountDeleteCancel;

  /// Confirms the account deletion.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get accountDeleteConfirm;

  /// Shown after the deletion.
  ///
  /// In en, this message translates to:
  /// **'Your account has been deleted.'**
  String get accountDeleted;

  /// Shown when the account is deleted but Apple's access could not be revoked automatically.
  ///
  /// In en, this message translates to:
  /// **'Your account has been deleted. To also remove the app’s access to your Apple ID, open iPhone Settings › your name › Sign in with Apple.'**
  String get accountDeletedAppleAccess;

  /// Shown when the deletion failed; nothing on the device changed.
  ///
  /// In en, this message translates to:
  /// **'Your account could not be deleted. Check your connection and try again.'**
  String get accountDeleteFailed;

  /// Dialog title when the Apple ID already has an account.
  ///
  /// In en, this message translates to:
  /// **'Restore your account?'**
  String get accountRestoreTitle;

  /// Dialog text before merging this guest into the existing account.
  ///
  /// In en, this message translates to:
  /// **'This Apple ID already has a NEON TOWER account. Its progress and purchases will be restored on this iPhone, and what you have here will be added to it. Nothing is lost.'**
  String get accountRestoreBody;

  /// Confirms restoring the existing account.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get accountRestoreConfirm;

  /// Shown after the merge.
  ///
  /// In en, this message translates to:
  /// **'Your account has been restored.'**
  String get accountRestored;

  /// Shown while the server has not confirmed the merge.
  ///
  /// In en, this message translates to:
  /// **'You are signed in. Restoring your progress and purchases will finish as soon as you are online.'**
  String get accountRestorePending;

  /// Shown when restoring failed before anything changed.
  ///
  /// In en, this message translates to:
  /// **'Your account could not be restored. Nothing has changed. Check your connection and try again.'**
  String get accountRestoreFailed;

  /// Button; also confirms.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get accountSignOut;

  /// Dialog title.
  ///
  /// In en, this message translates to:
  /// **'Sign out?'**
  String get accountSignOutTitle;

  /// Dialog text.
  ///
  /// In en, this message translates to:
  /// **'Your progress, Coins, Gems and skins stay saved in your account. This iPhone starts again as a new guest. Sign in with Apple to get everything back.'**
  String get accountSignOutBody;

  /// Shown after signing out.
  ///
  /// In en, this message translates to:
  /// **'You are signed out.'**
  String get accountSignedOut;

  /// Signing out needs a last sync.
  ///
  /// In en, this message translates to:
  /// **'Your latest progress could not be saved, so you are still signed in. Check your connection and try again.'**
  String get accountSignOutOffline;

  /// Second dialog title.
  ///
  /// In en, this message translates to:
  /// **'Not everything is saved yet'**
  String get accountSignOutUnsavedTitle;

  /// Second dialog text.
  ///
  /// In en, this message translates to:
  /// **'Some of the Coins, Gems or skins on this iPhone are not saved in your account yet. If you sign out now, they will be lost.'**
  String get accountSignOutUnsavedBody;

  /// Confirms losing what is not saved.
  ///
  /// In en, this message translates to:
  /// **'Sign out anyway'**
  String get accountSignOutAnyway;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'fr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'fr':
      return AppLocalizationsFr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
