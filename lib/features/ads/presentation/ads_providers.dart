import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/environment/app_environment.dart';
import '../../../core/time/clock.dart';
import '../../../infrastructure/ads/ads_gateway.dart';
import '../../../infrastructure/ads/consent_service.dart';
import '../../../infrastructure/remote_config/remote_config_service.dart';
import '../../../infrastructure/storage/shared_preferences_provider.dart';
import '../data/ads_state_repository.dart';
import '../domain/ad_policy.dart';
import '../domain/ads_config.dart';
import '../domain/interstitial_pacing.dart';

// --- Configuration ---------------------------------------------------------

/// Active `ads_config`: remote if valid, else the defaults for the
/// environment (development: on with Google test ads; production: off).
final adsConfigProvider = Provider<AdsConfig>((ref) {
  ref.watch(remoteConfigRevisionProvider);
  final development = ref.watch(appEnvironmentProvider).isDevelopment;
  final raw = ref
      .watch(remoteConfigServiceProvider)
      .getString(AdsConfig.parameterKey);
  if (raw.trim().isEmpty) {
    return AdsConfig.defaultsFor(development: development);
  }
  try {
    return AdsConfig.parse(raw);
  } on InvalidAdsConfig catch (e) {
    if (kDebugMode) debugPrint('ads_config rejected: $e');
    return AdsConfig.defaultsFor(development: development);
  }
});

/// Development-only UMP / SDK test settings, from build defines:
/// `--dart-define=UMP_FORCE_EEA=true`,
/// `--dart-define=ADMOB_TEST_DEVICE_IDS=id1,id2`.
final consentDebugProvider = Provider<ConsentDebug>((ref) {
  if (!ref.watch(appEnvironmentProvider).isDevelopment) return ConsentDebug.off;
  const ids = String.fromEnvironment('ADMOB_TEST_DEVICE_IDS');
  return ConsentDebug(
    forceEea: const bool.fromEnvironment('UMP_FORCE_EEA'),
    testDeviceIds: [
      for (final id in ids.split(','))
        if (id.trim().isNotEmpty) id.trim(),
    ],
  );
});

final adsStateRepositoryProvider = Provider<AdsStateRepository>(
  (ref) => AdsStateRepository(ref.watch(sharedPreferencesProvider)),
);

// --- State -----------------------------------------------------------------

enum AdSlotState { idle, blocked, loading, ready, failed, showing }

/// One placement as seen by the diagnostics and the UI.
class SlotStatus {
  const SlotStatus({
    this.state = AdSlotState.idle,
    this.blocked,
    this.lastError,
    this.loads = 0,
    this.failures = 0,
    this.shows = 0,
  });

  final AdSlotState state;
  final AdBlockReason? blocked;
  final String? lastError;
  final int loads;
  final int failures;
  final int shows;

  SlotStatus copyWith({
    AdSlotState? state,
    AdBlockReason? blocked,
    bool clearBlocked = false,
    String? lastError,
    int? loads,
    int? failures,
    int? shows,
  }) => SlotStatus(
    state: state ?? this.state,
    blocked: clearBlocked ? null : (blocked ?? this.blocked),
    lastError: lastError ?? this.lastError,
    loads: loads ?? this.loads,
    failures: failures ?? this.failures,
    shows: shows ?? this.shows,
  );
}

class AdsStatus {
  const AdsStatus({
    this.started = false,
    this.consent = ConsentState.unknown,
    this.sdk,
    this.sdkError,
    this.rewarded = const SlotStatus(),
    this.interstitial = const SlotStatus(),
    this.pacing = PacingState.initial,
    this.lastInterstitialDecision,
  });

  final bool started;
  final ConsentState consent;

  /// Null until the SDK is initialized (only after consent allows ads).
  final AdsSdkStatus? sdk;
  final String? sdkError;
  final SlotStatus rewarded;
  final SlotStatus interstitial;
  final PacingState pacing;

  /// Why the last interstitial opportunity was skipped (null: shown).
  final AdBlockReason? lastInterstitialDecision;

  AdsStatus copyWith({
    bool? started,
    ConsentState? consent,
    AdsSdkStatus? sdk,
    String? sdkError,
    SlotStatus? rewarded,
    SlotStatus? interstitial,
    PacingState? pacing,
    AdBlockReason? lastInterstitialDecision,
    bool clearDecision = false,
  }) => AdsStatus(
    started: started ?? this.started,
    consent: consent ?? this.consent,
    sdk: sdk ?? this.sdk,
    sdkError: sdkError ?? this.sdkError,
    rewarded: rewarded ?? this.rewarded,
    interstitial: interstitial ?? this.interstitial,
    pacing: pacing ?? this.pacing,
    lastInterstitialDecision: clearDecision
        ? null
        : (lastInterstitialDecision ?? this.lastInterstitialDecision),
  );
}

/// Result of a rewarded Second Chance attempt.
enum RewardedOutcome {
  /// The SDK confirmed the reward: revive now.
  earned,

  /// Closed before the reward: no revive.
  notEarned,

  /// No ad ready, consent missing, or the ad failed to show.
  unavailable,

  /// This run's reward was already granted.
  alreadyUsed,
}

// --- Controller ------------------------------------------------------------

final adsControllerProvider = NotifierProvider<AdsController, AdsStatus>(
  AdsController.new,
);

/// Consent → SDK → preload → show, with every rule of docs/ADS_PLAN.md.
/// Screens use only [showRewardedSecondChance], [recordCompletedRun] and
/// [maybeShowInterstitial]; nothing here ever blocks gameplay.
class AdsController extends Notifier<AdsStatus> {
  static const loadTimeout = Duration(seconds: 30);
  static const adLifetime = Duration(hours: 1);
  static const firstRetry = Duration(seconds: 30);
  static const maxRetry = Duration(minutes: 10);

  final _rewarded = _Slot<RewardedAd>(AdPlacement.secondChanceRewarded);
  final _interstitial = _Slot<FullScreenAd>(AdPlacement.runEndInterstitial);

  /// Runs whose reward was granted (one reward per run).
  final _rewardedTickets = Expando<bool>('rewarded');
  bool _showing = false;
  bool _rewardedThisRun = false;
  bool _consentRunning = false;
  DateTime? _resumedAt;

  AdsGateway get _gateway => ref.read(adsGatewayProvider);
  DateTime _now() => ref.read(clockProvider)();

  @override
  AdsStatus build() {
    ref.onDispose(() {
      for (final slot in [_rewarded, _interstitial]) {
        slot.discard();
      }
    });
    ref.listen(adsConfigProvider, (_, _) => _onConfigChanged());
    return AdsStatus(pacing: ref.read(adsStateRepositoryProvider).load());
  }

  bool get _development => ref.read(appEnvironmentProvider).isDevelopment;

  ({String? unit, AdBlockReason? blocked}) _unitFor(AdPlacement p) =>
      AdPolicy.unitFor(
        p,
        development: _development,
        config: ref.read(adsConfigProvider),
      );

  bool get _anyPlacementPossible =>
      AdPlacement.values.any((p) => _unitFor(p).blocked == null);

  // --- Start-up and consent -------------------------------------------------

  /// After the first frame (main.dart): UMP, then the SDK and preloads if
  /// consent allows. Skipped entirely while no placement can run (e.g.
  /// production before launch approval). Never throws.
  Future<void> start() async {
    if (state.started) return;
    state = state.copyWith(started: true);
    await _gatherConsent();
  }

  Future<void> _gatherConsent() async {
    if (!_anyPlacementPossible || _consentRunning) {
      _refreshSlots();
      return;
    }
    _consentRunning = true;
    try {
      final consent = await ref
          .read(consentServiceProvider)
          .gather(ref.read(consentDebugProvider));
      if (!ref.mounted) return;
      await _applyConsent(consent);
    } finally {
      _consentRunning = false;
    }
  }

  Future<void> _applyConsent(ConsentState consent) async {
    state = state.copyWith(consent: consent);
    if (!consent.canRequestAds) {
      _refreshSlots();
      return;
    }
    if (state.sdk == null) {
      try {
        final sdk = await _gateway.initialize(
          testDeviceIds: ref.read(consentDebugProvider).testDeviceIds,
        );
        if (!ref.mounted) return;
        state = state.copyWith(sdk: sdk);
      } on Object catch (e) {
        if (!ref.mounted) return;
        state = state.copyWith(sdkError: '$e');
        _refreshSlots();
        return;
      }
    }
    _refreshSlots();
  }

  /// Google's privacy options form; a new choice applies at once (ads
  /// loaded under the previous choice are discarded).
  Future<void> showPrivacyOptions() async {
    final consent = await ref.read(consentServiceProvider).showPrivacyOptions();
    if (!ref.mounted) return;
    _rewarded.discard();
    _interstitial.discard();
    await _applyConsent(consent);
  }

  /// Development tool: forget the consent choice (asked again next launch).
  Future<void> resetConsent() async {
    await ref.read(consentServiceProvider).reset();
    if (!ref.mounted) return;
    state = state.copyWith(consent: ConsentState.unknown);
    _refreshSlots();
  }

  Future<String?> openAdInspector() => _gateway.openAdInspector();

  /// The app came back from the background (no interstitial right away).
  void notifyResumed() => _resumedAt = _now();

  void _onConfigChanged() {
    if (!state.started) return;
    if (state.consent.status == ConsentStatus.unknown &&
        _anyPlacementPossible) {
      unawaited(_gatherConsent());
    } else {
      _refreshSlots();
    }
  }

  // --- Loading --------------------------------------------------------------

  _Slot<Object> _slot(AdPlacement p) => switch (p) {
    AdPlacement.secondChanceRewarded => _rewarded,
    AdPlacement.runEndInterstitial => _interstitial,
  };

  /// Brings both placements in line with the current rules.
  void _refreshSlots() {
    for (final p in AdPlacement.values) {
      _ensureLoaded(p);
    }
  }

  AdBlockReason? _requestBlock(AdPlacement p) {
    final unit = _unitFor(p);
    if (unit.blocked != null) return unit.blocked;
    if (!state.consent.canRequestAds) return AdBlockReason.consentNotGiven;
    if (state.sdk == null) return AdBlockReason.sdkNotReady;
    return null;
  }

  void _ensureLoaded(AdPlacement p) {
    if (!ref.mounted) return;
    final slot = _slot(p);
    final blocked = _requestBlock(p);
    if (blocked != null) {
      slot.discard();
      _setSlot(
        p,
        (s) => s.copyWith(state: AdSlotState.blocked, blocked: blocked),
      );
      return;
    }
    if (slot.ad != null && _now().difference(slot.loadedAt!) >= adLifetime) {
      slot.discard(); // expired
    }
    if (slot.ad != null) {
      _setSlot(
        p,
        (s) => s.copyWith(state: AdSlotState.ready, clearBlocked: true),
      );
      return;
    }
    if (slot.loading || (slot.retry?.isActive ?? false)) return;
    _load(p, _unitFor(p).unit!);
  }

  void _load(AdPlacement p, String unit) {
    final slot = _slot(p);
    final generation = ++slot.generation;
    slot.loading = true;
    _setSlot(
      p,
      (s) => s.copyWith(
        state: AdSlotState.loading,
        clearBlocked: true,
        loads: s.loads + 1,
      ),
    );
    var settled = false;
    final timeout = Timer(loadTimeout, () {
      if (settled) return;
      settled = true;
      _loadFailed(p, generation, 'timeout after ${loadTimeout.inSeconds}s');
    });
    slot.timeout = timeout;
    final Future<Object> request = switch (p) {
      AdPlacement.secondChanceRewarded => _gateway.loadRewarded(unit),
      AdPlacement.runEndInterstitial => _gateway.loadInterstitial(unit),
    };
    request.then(
      (ad) {
        // Late (after the timeout) or stale (discarded meanwhile): dispose.
        if (settled || generation != slot.generation || !ref.mounted) {
          unawaited(_disposeAd(ad));
          return;
        }
        settled = true;
        timeout.cancel();
        slot
          ..loading = false
          ..attempt = 0
          ..ad = ad
          ..loadedAt = _now();
        _setSlot(p, (s) => s.copyWith(state: AdSlotState.ready));
      },
      onError: (Object e) {
        if (settled) return;
        settled = true;
        timeout.cancel();
        _loadFailed(p, generation, e is AdLoadException ? e.message : '$e');
      },
    );
  }

  void _loadFailed(AdPlacement p, int generation, String error) {
    final slot = _slot(p);
    if (generation != slot.generation || !ref.mounted) return;
    slot
      ..loading = false
      ..attempt += 1;
    // Backoff: 30 s, 1 min, 2 min… up to 10 min.
    final delay = Duration(
      seconds: min(
        firstRetry.inSeconds * pow(2, slot.attempt - 1).toInt(),
        maxRetry.inSeconds,
      ),
    );
    slot.retry = Timer(delay, () => _ensureLoaded(p));
    _setSlot(
      p,
      (s) => s.copyWith(
        state: AdSlotState.failed,
        lastError: error,
        failures: s.failures + 1,
      ),
    );
  }

  static Future<void> _disposeAd(Object ad) => switch (ad) {
    final RewardedAd a => a.dispose(),
    final FullScreenAd a => a.dispose(),
    _ => Future.value(),
  };

  void _setSlot(AdPlacement p, SlotStatus Function(SlotStatus) change) {
    if (!ref.mounted) return;
    state = switch (p) {
      AdPlacement.secondChanceRewarded => state.copyWith(
        rewarded: change(state.rewarded),
      ),
      AdPlacement.runEndInterstitial => state.copyWith(
        interstitial: change(state.interstitial),
      ),
    };
  }

  /// Takes the loaded ad of [p] if it is still valid (else null).
  T? _take<T extends Object>(_Slot<T> slot) {
    final ad = slot.ad;
    if (ad == null) return null;
    if (_now().difference(slot.loadedAt!) >= adLifetime) {
      slot.discard();
      return null;
    }
    slot
      ..ad = null
      ..loadedAt = null;
    return ad;
  }

  /// Presents a full-screen ad; true if it was shown (then dismissed).
  Future<bool> _present(
    AdPlacement p,
    Future<void> Function(FullScreenCallbacks) show,
  ) async {
    _showing = true;
    _setSlot(p, (s) => s.copyWith(state: AdSlotState.showing));
    final ended = Completer<bool>();
    try {
      await show(
        FullScreenCallbacks(
          onDismissed: () {
            if (!ended.isCompleted) ended.complete(true);
          },
          onFailedToShow: (error) {
            _setSlot(p, (s) => s.copyWith(lastError: error));
            if (!ended.isCompleted) ended.complete(false);
          },
        ),
      );
    } on Object catch (e) {
      _setSlot(p, (s) => s.copyWith(lastError: '$e'));
      if (!ended.isCompleted) ended.complete(false);
    }
    final shown = await ended.future;
    _showing = false;
    if (!ref.mounted) return shown;
    _setSlot(
      p,
      (s) => s.copyWith(
        state: AdSlotState.idle,
        shows: shown ? s.shows + 1 : s.shows,
      ),
    );
    _ensureLoaded(p); // preload the next one
    return shown;
  }

  // --- Rewarded Second Chance ----------------------------------------------

  /// Whether the "watch an ad" option can be offered at all (policy and
  /// consent allow it), even if no ad is loaded right now.
  bool get rewardedOffered =>
      _requestBlock(AdPlacement.secondChanceRewarded) == null;

  /// Shows the rewarded ad for the run identified by [runTicket] (any
  /// object unique to the run). Returns [RewardedOutcome.earned] only when
  /// the SDK's reward callback fired, once per run.
  Future<RewardedOutcome> showRewardedSecondChance(Object runTicket) async {
    if (_rewardedTickets[runTicket] ?? false) {
      return RewardedOutcome.alreadyUsed;
    }
    if (_showing || !rewardedOffered) return RewardedOutcome.unavailable;
    final ad = _take(_rewarded);
    if (ad == null) {
      _ensureLoaded(AdPlacement.secondChanceRewarded);
      return RewardedOutcome.unavailable;
    }
    var earned = false;
    final shown = await _present(
      AdPlacement.secondChanceRewarded,
      (callbacks) => ad.show(callbacks, onEarnedReward: () => earned = true),
    );
    if (shown) _recordFullScreen(InterstitialPacing.recordRewarded);
    if (!earned) {
      return shown ? RewardedOutcome.notEarned : RewardedOutcome.unavailable;
    }
    _rewardedTickets[runTicket] = true;
    _rewardedThisRun = true;
    return RewardedOutcome.earned;
  }

  // --- Interstitial ---------------------------------------------------------

  /// A run ended and its result is shown (Levels or Infinity; a revived run
  /// counts once).
  void recordCompletedRun() =>
      _savePacing(InterstitialPacing.recordCompletedRun(state.pacing));

  /// Called when the player leaves a results screen (the only interstitial
  /// opportunity). Completes when the ad (if any) is closed; returns at once
  /// when no ad is due or ready.
  Future<void> maybeShowInterstitial() async {
    final rewardedThisRun = _rewardedThisRun;
    _rewardedThisRun = false;
    final reason =
        _requestBlock(AdPlacement.runEndInterstitial) ??
        (_showing ? AdBlockReason.anotherAdShowing : null) ??
        InterstitialPacing.check(
          state.pacing,
          ref.read(adsConfigProvider),
          now: _now(),
          resumedAt: _resumedAt,
          rewardedThisRun: rewardedThisRun,
        ) ??
        (_interstitial.ad == null ? AdBlockReason.notLoaded : null);
    if (reason != null) {
      state = state.copyWith(lastInterstitialDecision: reason);
      _ensureLoaded(AdPlacement.runEndInterstitial);
      return;
    }
    final ad = _take(_interstitial);
    if (ad == null) {
      state = state.copyWith(lastInterstitialDecision: AdBlockReason.notLoaded);
      _ensureLoaded(AdPlacement.runEndInterstitial);
      return;
    }
    state = state.copyWith(clearDecision: true);
    final shown = await _present(AdPlacement.runEndInterstitial, ad.show);
    if (shown) _recordFullScreen(InterstitialPacing.recordInterstitial);
  }

  void _recordFullScreen(PacingState Function(PacingState, DateTime) record) =>
      _savePacing(record(state.pacing, _now()));

  void _savePacing(PacingState pacing) {
    if (!ref.mounted) return;
    state = state.copyWith(pacing: pacing);
    unawaited(ref.read(adsStateRepositoryProvider).save(pacing));
  }
}

/// One preloaded ad per placement.
class _Slot<T extends Object> {
  _Slot(this.placement);

  final AdPlacement placement;
  T? ad;
  DateTime? loadedAt;
  bool loading = false;
  int attempt = 0;

  /// Bumped on every load and discard: a late answer from an older request
  /// is disposed instead of used.
  int generation = 0;
  Timer? retry;
  Timer? timeout;

  void discard() {
    final current = ad;
    ad = null;
    loadedAt = null;
    loading = false;
    attempt = 0;
    generation++;
    retry?.cancel();
    timeout?.cancel();
    if (current != null) unawaited(AdsController._disposeAd(current));
  }
}
