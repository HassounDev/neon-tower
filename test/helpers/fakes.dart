import 'dart:async';

import 'package:neon_tower/features/profile/domain/player_stats.dart';
import 'package:neon_tower/infrastructure/ads/ads_gateway.dart';
import 'package:neon_tower/infrastructure/ads/consent_service.dart';
import 'package:neon_tower/infrastructure/audio/sound_service.dart';
import 'package:neon_tower/infrastructure/auth/auth_service.dart';
import 'package:neon_tower/infrastructure/backend/account_deletion_api.dart';
import 'package:neon_tower/infrastructure/backend/account_merge_api.dart';
import 'package:neon_tower/infrastructure/backend/backend_api.dart';
import 'package:neon_tower/infrastructure/backend/ledger_sync_api.dart';
import 'package:neon_tower/infrastructure/backend/progress_sync_api.dart';
import 'package:neon_tower/infrastructure/haptics/haptics_service.dart';
import 'package:neon_tower/infrastructure/links/external_links.dart';
import 'package:neon_tower/infrastructure/store/store_gateway.dart';

/// Records the haptics the app asks for (no platform channel).
class FakeHapticsService implements HapticsService {
  final played = <String>[];

  @override
  Future<void> selection() async => played.add('selection');

  @override
  Future<void> light() async => played.add('light');

  @override
  Future<void> medium() async => played.add('medium');

  @override
  Future<void> heavy() async => played.add('heavy');
}

/// Records the sound effects the app asks for.
class FakeSoundService implements SoundService {
  final played = <SoundEffect>[];
  var preloaded = false;

  @override
  Future<void> preload() async => preloaded = true;

  @override
  Future<void> play(SoundEffect effect) async => played.add(effect);
}

/// In-memory App Store: scripted products and transactions, no StoreKit.
class FakeStoreGateway implements StoreGateway {
  FakeStoreGateway({this.available = true, Map<String, String>? prices})
    : prices = prices ?? {};

  bool available;

  /// productId → localized price ("0,99 €").
  final Map<String, String> prices;
  final _updates = StreamController<List<StorePurchase>>.broadcast();
  final bought = <(String, String)>[];
  final completed = <String?>[];

  bool get hasListener => _updates.hasListener;

  /// Emits a transaction update, as StoreKit would.
  void emit(StorePurchase purchase) => _updates.add([purchase]);

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<List<StoreProduct>> products(Set<String> ids) async => [
    for (final id in ids)
      if (prices[id] case final price?)
        StoreProduct(id: id, title: id, price: price),
  ];

  @override
  Stream<List<StorePurchase>> get purchaseUpdates => _updates.stream;

  @override
  Future<void> buy(String productId, {required String accountToken}) async =>
      bought.add((productId, accountToken));

  @override
  Future<void> complete(StorePurchase purchase) async =>
      completed.add(purchase.transactionId);
}

/// Server with scripted verification results.
class FakeBackendApi implements BackendApi {
  FakeBackendApi({this.canVerifyPurchases = true});

  @override
  bool canVerifyPurchases;

  /// transactionId → outcome; default: credited with [defaultGrant].
  final outcomes = <String, VerifyOutcome>{};
  PurchaseGrant Function(String transactionId, String productId)? defaultGrant;
  final credited = <PurchaseGrant>[];
  final verifyCalls = <String>[];

  @override
  Future<VerifyOutcome> verifyPurchase({
    required String transactionId,
    required String productId,
    required String signedTransaction,
  }) async {
    verifyCalls.add(transactionId);
    final outcome =
        outcomes[transactionId] ??
        PurchaseCredited(
          defaultGrant?.call(transactionId, productId) ??
              PurchaseGrant(
                transactionId: transactionId,
                productId: productId,
                gems: 50,
              ),
        );
    if (outcome case PurchaseCredited(:final grant)) credited.add(grant);
    return outcome;
  }

  @override
  Future<List<PurchaseGrant>> creditedPurchases() async => credited;
}

/// Scripted account: guest [uid] that can be linked to Apple.
class FakeAuthService implements AuthService {
  FakeAuthService({this.uid, this.linkResult});

  String? uid;

  /// Guest created by the next sign-in after [signOut].
  String? nextUid;

  /// What [confirmWithApple] returns.
  AppleConfirmation confirmation = const AppleConfirmed('code-1');
  int signOuts = 0;

  /// What [linkWithApple] returns (default: linked).
  LinkResult? linkResult;
  bool appleLinked = false;
  int linkCalls = 0;
  final _changes = StreamController<AccountInfo?>.broadcast();

  @override
  Future<String?> ensureSignedIn() async => uid;

  @override
  AccountInfo? get current => uid == null
      ? null
      : AccountInfo(
          uid: uid!,
          isAnonymous: !appleLinked,
          appleLinked: appleLinked,
          email: appleLinked ? 'relay@privaterelay.appleid.com' : null,
        );

  @override
  Stream<AccountInfo?> changes() => _changes.stream;

  @override
  Future<LinkResult> linkWithApple() async {
    linkCalls++;
    final result = linkResult;
    if (result != null) return result;
    appleLinked = true;
    _changes.add(current);
    return Linked(current!);
  }

  /// Apple account [switchToAppleAccount] signs in to.
  String appleUid = 'apple-1';

  /// Why the switch fails (default: it works).
  LinkResult? switchProblem;

  @override
  Future<LinkResult?> switchToAppleAccount(AppleAccountInUse account) async {
    if (switchProblem != null) return switchProblem;
    uid = appleUid;
    appleLinked = true;
    _changes.add(current);
    return null;
  }

  @override
  Future<AppleConfirmation> confirmWithApple() async => confirmation;

  @override
  Future<void> signOut() async {
    signOuts++;
    uid = nextUid;
    appleLinked = false;
  }
}

/// Records deletion requests and answers with [outcome].
class FakeAccountDeletionApi implements AccountDeletionApi {
  AccountDeletionOutcome outcome = AccountDeletionOutcome.deleted;
  final codes = <String?>[];

  @override
  Future<AccountDeletionOutcome> deleteAccount({
    String? appleAuthorizationCode,
  }) async {
    codes.add(appleAuthorizationCode);
    return outcome;
  }
}

/// Merge server with a scripted [ticket] and [outcome].
class FakeAccountMergeApi implements AccountMergeApi {
  String? ticket = 'ticket-1';
  MergeOutcome outcome = MergeOutcome.merged;

  /// Runs while the server handles [completeMerge].
  void Function()? onComplete;
  final completed = <String>[];

  @override
  Future<String?> prepareMerge() async => ticket;

  @override
  Future<MergeOutcome> completeMerge(String ticket) async {
    completed.add(ticket);
    onComplete?.call();
    return outcome;
  }
}

/// The server ledgers of all accounts, like functions/src/ledger_sync.ts.
class FakeLedgerServer implements LedgerSyncApi {
  final _ledgers = <String, List<SyncLine>>{};

  /// Ids of each call.
  final received = <List<String>>[];
  final held = <String>{};
  bool online = true;
  bool loseNextAnswer = false;

  /// Runs while the server handles a call.
  Future<void> Function()? during;

  /// Account named in the answers (default: the caller's).
  String? answerAs;

  /// Account that calls (the token of the real server).
  String uid = 'alice';
  static const page = 300;

  List<String> ids(String uid) => [for (final l in _of(uid)) l.id];

  List<SyncLine> _of(String uid) => _ledgers.putIfAbsent(uid, () => []);

  void add(
    String uid,
    String id,
    String kind, {
    int coins = 0,
    int gems = 0,
    List<String> items = const [],
  }) => _of(uid).add(
    SyncLine(
      id: id,
      kind: kind,
      coinsDelta: coins,
      gemsDelta: gems,
      sourceRef: 'test',
      createdAt: DateTime(2026),
      items: items,
    ),
  );

  @override
  Future<SyncPage?> sync({
    required List<SyncLine> lines,
    required int cursor,
  }) async {
    if (!online) return null;
    received.add([for (final l in lines) l.id]);
    final ledger = _of(uid);
    final heldNow = <String>{};
    for (final line in lines) {
      if (held.contains(line.id)) {
        heldNow.add(line.id);
      } else if (!ledger.any((l) => l.id == line.id)) {
        ledger.add(line);
      }
    }
    await during?.call();
    if (loseNextAnswer) {
      loseNextAnswer = false;
      return null;
    }
    final news = ledger.skip(cursor).take(page).toList();
    return SyncPage(
      uid: answerAs ?? uid,
      lines: news,
      cursor: cursor + news.length,
      held: heldNow,
      more: news.length == page,
    );
  }
}

/// One account's progress on the server, with the rules the tests need of
/// functions/src/progress.ts (its own tests cover the rest).
class FakeProgressServer implements ProgressSyncApi {
  final received = <ProgressUpload>[];
  final levels = <String, int>{};
  int infinityBest = 0;
  final stats = <String, PlayerStats>{};
  String? skin;
  DailyClaim? daily;

  /// Account named in the answers (the token of the real server).
  String uid = 'apple-1';
  bool online = true;

  /// Runs while the server handles a call.
  Future<void> Function()? during;

  @override
  Future<AccountProgress?> sync(ProgressUpload p) async {
    if (!online) return null;
    received.add(p);
    for (final MapEntry(:key, :value) in p.levels.entries) {
      if (value > (levels[key] ?? 0)) levels[key] = value;
    }
    if (p.infinityBest > infinityBest) infinityBest = p.infinityBest;
    stats[p.device] = PlayerStats.fromJson(p.stats);
    if (skin == null || p.skinChanged) skin = p.equippedSkin;
    daily ??= p.daily;
    await during?.call();
    return AccountProgress(
      uid: uid,
      levels: {...levels},
      infinityBest: infinityBest,
      otherStats: [
        for (final e in stats.entries)
          if (e.key != p.device) e.value,
      ].fold(PlayerStats.zero, (a, b) => a + b).toJson(),
      equippedSkin: skin,
      daily: daily,
    );
  }
}

/// Records the web pages the app opens.
class FakeExternalLinkOpener implements ExternalLinkOpener {
  bool result = true;
  final opened = <Uri>[];

  @override
  Future<bool> open(Uri url) async {
    opened.add(url);
    return result;
  }
}

/// Scripted ads SDK (no Google Mobile Ads in tests).
class FakeAdsGateway implements AdsGateway {
  FakeAdsGateway({this.fill = true});

  /// Whether loads succeed.
  bool fill;
  int initializations = 0;
  final rewardedLoads = <String>[];
  final interstitialLoads = <String>[];
  final shown = <String>[];
  final disposed = <String>[];

  /// How the next presentation behaves.
  FakeShow nextShow = FakeShow.complete;

  /// Pending loads when [holdLoads] is true (released by the test).
  bool holdLoads = false;
  final pending = <Completer<void>>[];

  @override
  Future<AdsSdkStatus> initialize({required List<String> testDeviceIds}) async {
    initializations++;
    return const AdsSdkStatus(
      version: 'fake-13',
      adapters: [
        AdapterInfo(
          name: 'GADMobileAds',
          ready: true,
          description: '',
          latency: 0.1,
        ),
      ],
    );
  }

  Future<void> _maybeHold() async {
    if (!holdLoads) return;
    final c = Completer<void>();
    pending.add(c);
    await c.future;
  }

  @override
  Future<FullScreenAd> loadInterstitial(String adUnitId) async {
    interstitialLoads.add(adUnitId);
    await _maybeHold();
    if (!fill) throw const AdLoadException('3 no fill');
    return _FakeAd(this, 'interstitial');
  }

  @override
  Future<RewardedAd> loadRewarded(String adUnitId) async {
    rewardedLoads.add(adUnitId);
    await _maybeHold();
    if (!fill) throw const AdLoadException('3 no fill');
    return _FakeAd(this, 'rewarded');
  }

  @override
  Future<String?> openAdInspector() async => null;
}

enum FakeShow {
  /// Shown, reward granted (rewarded), dismissed.
  complete,

  /// Shown, reward callback fired twice, dismissed.
  duplicateReward,

  /// Shown and closed before the reward.
  closeEarly,

  /// Fails to show.
  failToShow,
}

class _FakeAd implements FullScreenAd, RewardedAd {
  _FakeAd(this._gateway, this.kind);

  final FakeAdsGateway _gateway;
  final String kind;

  @override
  Future<void> show(
    FullScreenCallbacks callbacks, {
    void Function()? onEarnedReward,
  }) async {
    final mode = _gateway.nextShow;
    if (mode == FakeShow.failToShow) {
      callbacks.onFailedToShow('fake failure');
      return;
    }
    _gateway.shown.add(kind);
    callbacks.onShown?.call();
    if (mode == FakeShow.complete) onEarnedReward?.call();
    if (mode == FakeShow.duplicateReward) {
      onEarnedReward?.call();
      onEarnedReward?.call();
    }
    callbacks.onDismissed();
  }

  @override
  Future<void> dispose() async => _gateway.disposed.add(kind);
}

/// Scripted UMP.
class FakeConsentService implements ConsentService {
  FakeConsentService({this.result = denied});

  static const denied = ConsentState(status: ConsentStatus.required);
  static const granted = ConsentState(
    status: ConsentStatus.obtained,
    canRequestAds: true,
    privacyOptionsRequired: true,
  );

  ConsentState result;
  ConsentState? afterPrivacyOptions;
  int gathers = 0;
  ConsentDebug? lastDebug;

  @override
  Future<ConsentState> gather(ConsentDebug debug) async {
    gathers++;
    lastDebug = debug;
    return result;
  }

  @override
  Future<ConsentState> showPrivacyOptions() async =>
      result = afterPrivacyOptions ?? result;

  @override
  Future<void> reset() async => result = denied;
}
