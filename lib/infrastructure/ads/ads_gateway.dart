import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'google_ads_gateway.dart';

/// The ads SDK seen by the app (docs/ADS_PLAN.md §1): Google Mobile Ads with
/// mediation in [GoogleAdsGateway], fakes in tests. Mediation is configured
/// in the AdMob console; the app never knows which network served an ad.
abstract interface class AdsGateway {
  /// Initializes the SDK and every linked mediation adapter, once. Called
  /// only after UMP allowed ad requests.
  Future<AdsSdkStatus> initialize({required List<String> testDeviceIds});

  Future<FullScreenAd> loadInterstitial(String adUnitId);

  Future<RewardedAd> loadRewarded(String adUnitId);

  /// Google's Ad Inspector (mediation debugging); returns an error message
  /// when it cannot open (e.g. not a test device), else null on close.
  Future<String?> openAdInspector();
}

/// SDK version and the state of every adapter after initialization.
class AdsSdkStatus {
  const AdsSdkStatus({required this.version, required this.adapters});

  static const none = AdsSdkStatus(version: '', adapters: []);

  final String version;
  final List<AdapterInfo> adapters;
}

/// One mediation adapter (or Google's own network).
class AdapterInfo {
  const AdapterInfo({
    required this.name,
    required this.ready,
    required this.description,
    required this.latency,
  });

  final String name;
  final bool ready;
  final String description;

  /// Initialization latency in seconds.
  final double latency;
}

/// Thrown when an ad cannot be loaded (no fill, offline, invalid unit…).
class AdLoadException implements Exception {
  const AdLoadException(this.message);

  final String message;

  @override
  String toString() => 'AdLoadException: $message';
}

/// Callbacks of a full-screen presentation. Exactly one of [onDismissed]
/// or [onFailedToShow] ends a presentation.
class FullScreenCallbacks {
  const FullScreenCallbacks({
    this.onShown,
    required this.onDismissed,
    required this.onFailedToShow,
  });

  final void Function()? onShown;
  final void Function() onDismissed;
  final void Function(String error) onFailedToShow;
}

abstract interface class FullScreenAd {
  Future<void> show(FullScreenCallbacks callbacks);

  Future<void> dispose();
}

abstract interface class RewardedAd {
  /// [onEarnedReward] is the SDK's reward callback: the only signal that
  /// grants a reward (it may fire before or after dismissal).
  Future<void> show(
    FullScreenCallbacks callbacks, {
    required void Function() onEarnedReward,
  });

  Future<void> dispose();
}

/// No SDK (unsupported build, kill switch): nothing ever loads.
class NoAdsGateway implements AdsGateway {
  const NoAdsGateway();

  @override
  Future<AdsSdkStatus> initialize({
    required List<String> testDeviceIds,
  }) async => AdsSdkStatus.none;

  @override
  Future<FullScreenAd> loadInterstitial(String adUnitId) =>
      Future.error(const AdLoadException('ads unavailable'));

  @override
  Future<RewardedAd> loadRewarded(String adUnitId) =>
      Future.error(const AdLoadException('ads unavailable'));

  @override
  Future<String?> openAdInspector() async => 'ads unavailable';
}

/// Google Mobile Ads (overridden with fakes in tests).
final adsGatewayProvider = Provider<AdsGateway>((ref) => GoogleAdsGateway());
