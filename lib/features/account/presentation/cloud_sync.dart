import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../infrastructure/backend/progress_sync_api.dart';
import '../../../infrastructure/storage/shared_preferences_provider.dart';
import '../../infinity/presentation/infinity_providers.dart';
import '../../inventory/presentation/inventory_providers.dart';
import '../../levels/presentation/levels_providers.dart';
import '../../profile/presentation/profile_providers.dart';
import '../../rewards/presentation/rewards_providers.dart';
import '../../wallet/presentation/wallet_providers.dart';
import '../data/progress_sync_repository.dart';

final progressSyncRepositoryProvider = Provider<ProgressSyncRepository>(
  (ref) => ProgressSyncRepository(
    ref.watch(sharedPreferencesProvider),
    ref.watch(idGeneratorProvider),
  ),
);

/// Everything the account keeps: the wallet, then the progress (skins must be
/// owned before one can be equipped).
final cloudSyncProvider = Provider<WalletSync>((ref) {
  final sync = ref.watch(walletSyncFactoryProvider)(
    (uid) => _syncProgress(ref, uid),
  );
  ref.onDispose(sync.dispose);
  return sync;
});

/// Sends this iPhone's progress and takes over what the account has better
/// (docs/PHASE4_PLAN.md §4). Nothing here ever goes down, so a run finished
/// meanwhile is kept.
Future<bool> _syncProgress(Ref ref, String uid) async {
  final memory = ref.read(progressSyncRepositoryProvider);
  final stats = ref.read(playerStatsControllerProvider.notifier);
  final daily = ref.read(dailyRewardControllerProvider);
  final skins = ref.read(equippedSkinRepositoryProvider);
  final sentSkin = skins.load();
  final syncedSkin = memory.syncedSkin(uid);

  final account = await ref
      .read(progressSyncApiProvider)
      .sync(
        ProgressUpload(
          device: await memory.deviceId(),
          levels: ref.read(levelProgressControllerProvider).stars,
          infinityBest: ref.read(bestScoreControllerProvider),
          stats: stats.own.toJson(),
          equippedSkin: sentSkin,
          skinChanged: syncedSkin != null && syncedSkin != sentSkin,
          daily: daily.lastClaim == null || daily.streak < 1
              ? null
              : (lastClaim: daily.lastClaim!, streak: daily.streak),
        ),
      );
  if (!ref.mounted || account == null || account.uid != uid) return false;

  await ref
      .read(levelProgressControllerProvider.notifier)
      .adopt(account.levels);
  await ref
      .read(bestScoreControllerProvider.notifier)
      .record(account.infinityBest);
  await stats.adoptOthers(account.otherStats);
  if (account.daily case final claim?) {
    await ref
        .read(dailyRewardControllerProvider.notifier)
        .adopt(claim.lastClaim, claim.streak);
  }
  final skin = account.equippedSkin ?? sentSkin;
  // Unless the player just chose another one: sent next time.
  if (skin != sentSkin && skins.load() == sentSkin) {
    await ref.read(equippedSkinProvider.notifier).adopt(skin);
  }
  await memory.saveSynced(uid, skin);
  return true;
}
