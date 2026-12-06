import 'ad_policy.dart';
import 'ads_config.dart';

/// Persistent interstitial pacing state (AD4).
class PacingState {
  const PacingState({
    this.completedRuns = 0,
    this.runsSinceInterstitial = 0,
    this.lastFullScreenAt,
  });

  static const initial = PacingState();

  /// Completed runs since install (a result was shown).
  final int completedRuns;

  /// Completed runs since the last interstitial (or since install).
  final int runsSinceInterstitial;

  /// Last full-screen ad (interstitial or rewarded) shown.
  final DateTime? lastFullScreenAt;

  PacingState copyWith({
    int? completedRuns,
    int? runsSinceInterstitial,
    DateTime? lastFullScreenAt,
  }) => PacingState(
    completedRuns: completedRuns ?? this.completedRuns,
    runsSinceInterstitial: runsSinceInterstitial ?? this.runsSinceInterstitial,
    lastFullScreenAt: lastFullScreenAt ?? this.lastFullScreenAt,
  );
}

/// Interstitial rules (docs/ADS_PLAN.md §6, AD4): shown only when leaving
/// a results screen, at most once every N completed runs, never before the
/// grace runs, at least M seconds after any full-screen ad, never right
/// after a return from the background or a rewarded ad in the same run.
abstract final class InterstitialPacing {
  static const resumeGrace = Duration(seconds: 5);

  static PacingState recordCompletedRun(PacingState s) => s.copyWith(
    completedRuns: s.completedRuns + 1,
    runsSinceInterstitial: s.runsSinceInterstitial + 1,
  );

  static PacingState recordInterstitial(PacingState s, DateTime now) =>
      s.copyWith(runsSinceInterstitial: 0, lastFullScreenAt: now);

  static PacingState recordRewarded(PacingState s, DateTime now) =>
      s.copyWith(lastFullScreenAt: now);

  /// Null when an interstitial may be shown now.
  static AdBlockReason? check(
    PacingState s,
    AdsConfig config, {
    required DateTime now,
    DateTime? resumedAt,
    bool rewardedThisRun = false,
  }) {
    if (rewardedThisRun) return AdBlockReason.rewardedThisRun;
    if (s.completedRuns < config.interstitialFirstAfterCompletedRuns) {
      return AdBlockReason.firstRunsGrace;
    }
    if (s.runsSinceInterstitial < config.interstitialEveryCompletedRuns) {
      return AdBlockReason.notDueYet;
    }
    final last = s.lastFullScreenAt;
    if (last != null &&
        now.difference(last) <
            Duration(seconds: config.interstitialMinIntervalSeconds)) {
      return AdBlockReason.tooSoon;
    }
    if (resumedAt != null && now.difference(resumedAt) < resumeGrace) {
      return AdBlockReason.justResumed;
    }
    return null;
  }
}
