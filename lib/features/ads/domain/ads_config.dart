import 'dart:convert';

/// Thrown by [AdsConfig.parse] for a document outside the schema or bounds.
class InvalidAdsConfig implements Exception {
  const InvalidAdsConfig(this.message);

  final String message;

  @override
  String toString() => 'InvalidAdsConfig: $message';
}

/// Remote Config parameter `ads_config` (docs/ADS_PLAN.md §6). Remote
/// values can only restrict: they never bypass the production switch,
/// consent, test mode or the hard bounds below.
class AdsConfig {
  const AdsConfig({
    required this.enabled,
    required this.rewardedSecondChance,
    required this.interstitialEnabled,
    required this.interstitialEveryCompletedRuns,
    required this.interstitialMinIntervalSeconds,
    required this.interstitialFirstAfterCompletedRuns,
    this.rewardedUnitId = '',
    this.interstitialUnitId = '',
  });

  static const parameterKey = 'ads_config';
  static const schemaVersion = 1;

  /// Hard bounds (AD4: at most one interstitial every 3 runs, ≥ 60 s).
  static const everyRunsBounds = (min: 3, max: 20);
  static const minIntervalBounds = (min: 60, max: 3600);
  static const firstAfterBounds = (min: 3, max: 50);

  /// Approved rules (AD4), with every placement on.
  static const approved = AdsConfig(
    enabled: true,
    rewardedSecondChance: true,
    interstitialEnabled: true,
    interstitialEveryCompletedRuns: 3,
    interstitialMinIntervalSeconds: 60,
    interstitialFirstAfterCompletedRuns: 3,
  );

  /// Everything off.
  static const off = AdsConfig(
    enabled: false,
    rewardedSecondChance: false,
    interstitialEnabled: false,
    interstitialEveryCompletedRuns: 3,
    interstitialMinIntervalSeconds: 60,
    interstitialFirstAfterCompletedRuns: 3,
  );

  final bool enabled;
  final bool rewardedSecondChance;
  final bool interstitialEnabled;
  final int interstitialEveryCompletedRuns;
  final int interstitialMinIntervalSeconds;
  final int interstitialFirstAfterCompletedRuns;

  /// Production ad units (ignored in development, which always uses
  /// Google's test units).
  final String rewardedUnitId;
  final String interstitialUnitId;

  bool get rewardedActive => enabled && rewardedSecondChance;
  bool get interstitialActive => enabled && interstitialEnabled;

  static AdsConfig parse(String raw) {
    final Object? json;
    try {
      json = jsonDecode(raw);
    } on FormatException catch (e) {
      throw InvalidAdsConfig('not JSON: ${e.message}');
    }
    if (json is! Map<String, Object?>) {
      throw const InvalidAdsConfig('not an object');
    }
    if (json['schema_version'] != schemaVersion) {
      throw const InvalidAdsConfig('unsupported schema_version');
    }
    bool flag(Map<String, Object?> m, String key) => switch (m[key]) {
      final bool b => b,
      _ => throw InvalidAdsConfig('$key must be a boolean'),
    };
    int bounded(
      Map<String, Object?> m,
      String key,
      ({int min, int max}) bounds,
    ) => switch (m[key]) {
      final int v when v >= bounds.min && v <= bounds.max => v,
      _ => throw InvalidAdsConfig(
        '$key must be an integer in ${bounds.min}–${bounds.max}',
      ),
    };
    String unit(Map<String, Object?> m, String key) => switch (m[key]) {
      null => '',
      final String s when s.isEmpty || _unitPattern.hasMatch(s) => s,
      _ => throw InvalidAdsConfig('$key is not an ad unit id'),
    };

    final interstitial = switch (json['interstitial']) {
      final Map<String, Object?> m => m,
      _ => throw const InvalidAdsConfig('interstitial must be an object'),
    };
    final units = switch (json['ad_units_ios']) {
      null => const <String, Object?>{},
      final Map<String, Object?> m => m,
      _ => throw const InvalidAdsConfig('ad_units_ios must be an object'),
    };
    return AdsConfig(
      enabled: flag(json, 'enabled'),
      rewardedSecondChance: flag(json, 'rewarded_second_chance'),
      interstitialEnabled: flag(interstitial, 'enabled'),
      interstitialEveryCompletedRuns: bounded(
        interstitial,
        'every_completed_runs',
        everyRunsBounds,
      ),
      interstitialMinIntervalSeconds: bounded(
        interstitial,
        'min_interval_seconds',
        minIntervalBounds,
      ),
      interstitialFirstAfterCompletedRuns: bounded(
        interstitial,
        'first_after_completed_runs',
        firstAfterBounds,
      ),
      rewardedUnitId: unit(units, 'rewarded'),
      interstitialUnitId: unit(units, 'interstitial'),
    );
  }

  static final _unitPattern = RegExp(r'^ca-app-pub-\d{16}/\d{10}$');

  /// Development defaults: on (Google test ads only); production: off until
  /// launch approval.
  static AdsConfig defaultsFor({required bool development}) =>
      development ? approved : off;
}
