import 'dart:async';

import 'package:google_mobile_ads/google_mobile_ads.dart' as gma;

import 'ads_gateway.dart';

/// Google Mobile Ads SDK with AdMob mediation (the only file, with
/// google_consent_service.dart, that imports google_mobile_ads).
///
/// Requests carry no targeting, keywords or user ids; personalization is
/// decided by UMP / TCF. Maximum ad content rating: PG (AD5, revised
/// 2026-12-07 to match the AdMob account setting).
class GoogleAdsGateway implements AdsGateway {
  Future<AdsSdkStatus>? _initialized;

  static const _request = gma.AdRequest();

  @override
  Future<AdsSdkStatus> initialize({required List<String> testDeviceIds}) =>
      _initialized ??= () async {
        await gma.MobileAds.instance.updateRequestConfiguration(
          gma.RequestConfiguration(
            maxAdContentRating: gma.MaxAdContentRating.pg,
            testDeviceIds: testDeviceIds,
          ),
        );
        final status = await gma.MobileAds.instance.initialize();
        final version = await gma.MobileAds.instance.getVersionString();
        return AdsSdkStatus(
          version: version,
          adapters: [
            for (final MapEntry(key: name, value: s)
                in status.adapterStatuses.entries)
              AdapterInfo(
                name: name,
                ready: s.state == gma.AdapterInitializationState.ready,
                description: s.description,
                latency: s.latency,
              ),
          ],
        );
      }();

  @override
  Future<FullScreenAd> loadInterstitial(String adUnitId) {
    final result = Completer<FullScreenAd>();
    gma.InterstitialAd.load(
      adUnitId: adUnitId,
      request: _request,
      adLoadCallback: gma.InterstitialAdLoadCallback(
        onAdLoaded: (ad) => result.complete(_Interstitial(ad)),
        onAdFailedToLoad: (e) =>
            result.completeError(AdLoadException('${e.code} ${e.message}')),
      ),
    );
    return result.future;
  }

  @override
  Future<RewardedAd> loadRewarded(String adUnitId) {
    final result = Completer<RewardedAd>();
    gma.RewardedAd.load(
      adUnitId: adUnitId,
      request: _request,
      rewardedAdLoadCallback: gma.RewardedAdLoadCallback(
        onAdLoaded: (ad) => result.complete(_Rewarded(ad)),
        onAdFailedToLoad: (e) =>
            result.completeError(AdLoadException('${e.code} ${e.message}')),
      ),
    );
    return result.future;
  }

  @override
  Future<String?> openAdInspector() {
    final closed = Completer<String?>();
    gma.MobileAds.instance.openAdInspector(
      (e) => closed.complete(e == null ? null : '${e.code} ${e.message}'),
    );
    return closed.future;
  }
}

gma.FullScreenContentCallback<T> _callbacks<T extends gma.Ad>(
  FullScreenCallbacks c,
) => gma.FullScreenContentCallback<T>(
  onAdShowedFullScreenContent: (_) => c.onShown?.call(),
  onAdDismissedFullScreenContent: (ad) {
    ad.dispose();
    c.onDismissed();
  },
  onAdFailedToShowFullScreenContent: (ad, e) {
    ad.dispose();
    c.onFailedToShow('${e.code} ${e.message}');
  },
);

class _Interstitial implements FullScreenAd {
  _Interstitial(this._ad);

  final gma.InterstitialAd _ad;

  @override
  Future<void> show(FullScreenCallbacks callbacks) {
    _ad.fullScreenContentCallback = _callbacks<gma.InterstitialAd>(callbacks);
    return _ad.show();
  }

  @override
  Future<void> dispose() => _ad.dispose();
}

class _Rewarded implements RewardedAd {
  _Rewarded(this._ad);

  final gma.RewardedAd _ad;

  @override
  Future<void> show(
    FullScreenCallbacks callbacks, {
    required void Function() onEarnedReward,
  }) {
    _ad.fullScreenContentCallback = _callbacks<gma.RewardedAd>(callbacks);
    return _ad.show(onUserEarnedReward: (_, _) => onEarnedReward());
  }

  @override
  Future<void> dispose() => _ad.dispose();
}
