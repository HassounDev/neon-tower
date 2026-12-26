import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../firebase/firebase_initializer.dart';
import 'functions_backend_api.dart';

typedef DailyClaim = ({String lastClaim, int streak});

/// What this installation sends: its own statistics and the progress it has.
class ProgressUpload {
  const ProgressUpload({
    required this.device,
    required this.levels,
    required this.infinityBest,
    required this.stats,
    required this.equippedSkin,
    required this.skinChanged,
    this.daily,
  });

  final String device;
  final Map<String, int> levels;
  final int infinityBest;
  final Map<String, Object> stats;
  final String equippedSkin;

  /// The player chose the skin since the last sync of this account.
  final bool skinChanged;
  final DailyClaim? daily;

  Map<String, Object?> toJson() => {
    'device': device,
    'levels': levels,
    'infinityBest': infinityBest,
    'stats': stats,
    'equippedSkin': equippedSkin,
    'skinChanged': skinChanged,
    'daily': daily == null
        ? null
        : {'lastClaim': daily!.lastClaim, 'streak': daily!.streak},
  };
}

/// The account's progress, all installations together.
class AccountProgress {
  const AccountProgress({
    required this.uid,
    required this.levels,
    required this.infinityBest,
    required this.otherStats,
    this.equippedSkin,
    this.daily,
  });

  /// The account the server used.
  final String uid;
  final Map<String, int> levels;
  final int infinityBest;

  /// Statistics of the other installations.
  final Map<String, Object?> otherStats;
  final String? equippedSkin;
  final DailyClaim? daily;

  /// Null when anything is unexpected: nothing is applied, retried later.
  static AccountProgress? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final uid = raw['uid'];
    final levels = raw['levels'];
    final best = raw['infinityBest'];
    final stats = raw['otherStats'];
    final skin = raw['equippedSkin'];
    final daily = raw['daily'];
    if (uid is! String ||
        levels is! Map ||
        levels.entries.any((e) => e.key is! String || e.value is! int) ||
        best is! int ||
        stats is! Map ||
        skin is! String? ||
        daily is! Map?) {
      return null;
    }
    DailyClaim? claim;
    if (daily != null) {
      final lastClaim = daily['lastClaim'];
      final streak = daily['streak'];
      if (lastClaim is! String || streak is! int) return null;
      claim = (lastClaim: lastClaim, streak: streak);
    }
    return AccountProgress(
      uid: uid,
      levels: levels.cast<String, int>(),
      infinityBest: best,
      otherStats: stats.map((key, value) => MapEntry('$key', value)),
      equippedSkin: skin,
      daily: claim,
    );
  }
}

/// Progress sync on the server (functions/src/progress.ts).
abstract interface class ProgressSyncApi {
  /// Merges [progress] into the account and returns the result. Null when it
  /// can't be done now. Safe to repeat. Never throws.
  Future<AccountProgress?> sync(ProgressUpload progress);
}

class FunctionsProgressSyncApi implements ProgressSyncApi {
  FunctionsProgressSyncApi({CallFunction? call})
    : _call = call ?? _firebaseCall;

  static const timeout = Duration(seconds: 30);

  final CallFunction _call;

  static Future<Object?> _firebaseCall(
    String name,
    Map<String, Object?> data,
  ) async {
    final callable = FirebaseFunctions.instanceFor(
      region: FunctionsBackendApi.region,
    ).httpsCallable(name, options: HttpsCallableOptions(timeout: timeout));
    return (await callable.call<Object?>(data)).data;
  }

  @override
  Future<AccountProgress?> sync(ProgressUpload progress) async {
    try {
      return AccountProgress.fromJson(
        await _call('syncProgress', progress.toJson()),
      );
    } on Object {
      return null;
    }
  }
}

class NoProgressSyncApi implements ProgressSyncApi {
  const NoProgressSyncApi();

  @override
  Future<AccountProgress?> sync(ProgressUpload progress) async => null;
}

final progressSyncApiProvider = Provider<ProgressSyncApi>(
  (ref) => ref.watch(firebaseAvailableProvider)
      ? FunctionsProgressSyncApi()
      : const NoProgressSyncApi(),
);
