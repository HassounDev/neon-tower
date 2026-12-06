import 'ads_config.dart';

/// Production advertising is hard-disabled until launch approval
/// (docs/ADS_PLAN.md §1): production builds never request an ad, whatever
/// Remote Config says. Change only with explicit approval.
const productionAdsApproved = false;

enum AdPlacement { secondChanceRewarded, runEndInterstitial }

/// Why an ad is not requested or shown (shown in the diagnostics).
enum AdBlockReason {
  productionDisabled,
  remoteDisabled,
  placementDisabled,
  noAdUnit,
  consentNotGiven,
  sdkNotReady,
  notLoaded,
  anotherAdShowing,
  firstRunsGrace,
  notDueYet,
  tooSoon,
  justResumed,
  rewardedThisRun,
}

/// Google's public test ids for iOS: the only ids development builds use.
abstract final class AdTestIds {
  static const appId = 'ca-app-pub-3940256099942544~1458002511';
  static const rewarded = 'ca-app-pub-3940256099942544/1712485313';
  static const interstitial = 'ca-app-pub-3940256099942544/4411468910';

  static const publisher = 'ca-app-pub-3940256099942544';

  static bool isTestUnit(String id) => id.startsWith('$publisher/');
}

/// Request-side decisions (which unit, if any).
abstract final class AdPolicy {
  /// The ad unit for [placement], or the reason there is none.
  ///
  /// Development: always Google's test units (remote units ignored).
  /// Production: blocked while [productionAdsApproved] is false; then only
  /// remote units that are not Google test units.
  static ({String? unit, AdBlockReason? blocked}) unitFor(
    AdPlacement placement, {
    required bool development,
    required AdsConfig config,
    bool productionApproved = productionAdsApproved,
  }) {
    if (!development && !productionApproved) {
      return (unit: null, blocked: AdBlockReason.productionDisabled);
    }
    if (!config.enabled) {
      return (unit: null, blocked: AdBlockReason.remoteDisabled);
    }
    final active = switch (placement) {
      AdPlacement.secondChanceRewarded => config.rewardedActive,
      AdPlacement.runEndInterstitial => config.interstitialActive,
    };
    if (!active) return (unit: null, blocked: AdBlockReason.placementDisabled);
    if (development) {
      return (
        unit: switch (placement) {
          AdPlacement.secondChanceRewarded => AdTestIds.rewarded,
          AdPlacement.runEndInterstitial => AdTestIds.interstitial,
        },
        blocked: null,
      );
    }
    final remote = switch (placement) {
      AdPlacement.secondChanceRewarded => config.rewardedUnitId,
      AdPlacement.runEndInterstitial => config.interstitialUnitId,
    };
    if (remote.isEmpty || AdTestIds.isTestUnit(remote)) {
      return (unit: null, blocked: AdBlockReason.noAdUnit);
    }
    return (unit: remote, blocked: null);
  }
}
