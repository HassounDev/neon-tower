import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/time/clock.dart';
import '../../../infrastructure/auth/auth_service.dart';
import '../../../infrastructure/auth/pending_merge.dart';
import '../../../infrastructure/backend/account_deletion_api.dart';
import '../../../infrastructure/backend/account_merge_api.dart';
import '../../../infrastructure/database/app_database.dart';
import '../../../infrastructure/storage/shared_preferences_provider.dart';
import '../../infinity/presentation/infinity_providers.dart';
import '../../inventory/presentation/inventory_providers.dart';
import '../../levels/presentation/levels_providers.dart';
import '../../profile/presentation/profile_providers.dart';
import '../../purchases/presentation/purchases_providers.dart';
import '../../rewards/presentation/rewards_providers.dart';
import '../../wallet/domain/wallet.dart';
import '../../wallet/presentation/wallet_providers.dart';
import '../data/link_prompt_repository.dart';
import '../domain/link_prompt_policy.dart';
import 'cloud_sync.dart';

final linkPromptRepositoryProvider = Provider<LinkPromptRepository>(
  (ref) => LinkPromptRepository(ref.watch(sharedPreferencesProvider)),
);

/// Whether to suggest Sign in with Apple now (null: no).
final linkPromptReasonProvider = Provider<LinkPromptReason?>((ref) {
  final account = ref.watch(accountInfoProvider).value;
  final history = ref.watch(walletHistoryProvider).value ?? const [];
  final progress = ref.watch(levelProgressControllerProvider);
  return LinkPromptPolicy.reasonToPrompt(
    hasAccount: account != null,
    isGuest: account != null && !account.appleLinked,
    hasPurchase: history.any((e) => e.kind == LedgerKind.purchase),
    completedLevels: progress.stars.values.where((s) => s > 0).length,
    now: ref.watch(clockProvider)(),
    lastPromptAt: ref.watch(linkPromptRepositoryProvider).lastPromptAt(),
  );
});

/// How signing out ended.
enum SignOutResult {
  signedOut,

  /// Still signed in: the latest changes could not be saved to the account.
  offline,

  /// Still signed in: the server doesn't accept some wallet lines yet; they
  /// would be lost.
  unsaved,
}

/// How a deletion request ended.
enum DeletionResult { deleted, deletedAppleAccessRemains, cancelled, failed }

/// How restoring an existing Apple account ended.
enum RestoreResult {
  restored,

  /// Signed in to the Apple account; the guest's data follows as soon as the
  /// server answers.
  pending,
  cancelled,

  /// Nothing changed: still the guest.
  failed,
}

/// The Account screen's state: whether a request is in progress and its last
/// outcome.
class AccountUiState {
  const AccountUiState({this.busy = false, this.lastResult});

  final bool busy;
  final LinkResult? lastResult;
}

final accountControllerProvider =
    NotifierProvider<AccountController, AccountUiState>(AccountController.new);

class AccountController extends Notifier<AccountUiState> {
  @override
  AccountUiState build() => const AccountUiState();

  /// Links the guest account to Sign in with Apple (same uid).
  Future<LinkResult> linkWithApple() async {
    state = const AccountUiState(busy: true);
    final result = await ref.read(authServiceProvider).linkWithApple();
    if (!ref.mounted) return result;
    state = AccountUiState(lastResult: result);
    if (result is Linked) ref.invalidate(accountInfoProvider);
    return result;
  }

  /// Signs in to the Apple account the player already has and merges this
  /// guest into it (docs/PHASE4_PLAN.md §2). Until the switch, any problem
  /// leaves the guest as it was; after it, the saved ticket is retried until
  /// the server answers. What is on this iPhone stays in every case.
  Future<RestoreResult> restoreAppleAccount(AppleAccountInUse account) async {
    final auth = ref.read(authServiceProvider);
    final guest = auth.current;
    if (state.busy || guest == null) return RestoreResult.failed;
    state = const AccountUiState(busy: true);
    try {
      final ticket = await ref.read(accountMergeApiProvider).prepareMerge();
      if (ticket == null) return RestoreResult.failed;
      final pending = ref.read(pendingMergeProvider.notifier);
      await pending.save(PendingMerge(guestUid: guest.uid, ticket: ticket));
      final problem = await auth.switchToAppleAccount(account);
      if (problem != null) {
        await pending.clear();
        return problem is LinkCancelled
            ? RestoreResult.cancelled
            : RestoreResult.failed;
      }
      ref
        ..invalidate(authUidProvider)
        ..invalidate(accountInfoProvider);
      return await _finishMerge()
          ? RestoreResult.restored
          : RestoreResult.pending;
    } finally {
      if (ref.mounted) state = const AccountUiState();
    }
  }

  /// Finishes a merge interrupted by a lost connection or a closed app
  /// (start-up, return to the app).
  Future<void> resumeMerge() async {
    if (state.busy || ref.read(pendingMergeProvider) == null) return;
    state = const AccountUiState(busy: true);
    try {
      await _finishMerge();
    } finally {
      if (ref.mounted) state = const AccountUiState();
    }
  }

  /// True when no merge is pending any more.
  Future<bool> _finishMerge() async {
    final merge = ref.read(pendingMergeProvider);
    if (merge == null) return true;
    await ref.read(authUidProvider.future);
    final account = ref.read(authServiceProvider).current;
    if (account == null) return false;
    final pending = ref.read(pendingMergeProvider.notifier);
    if (!account.appleLinked) {
      // The app closed before the switch: still the guest, nothing to merge.
      await pending.clear();
      return true;
    }
    final outcome = await ref
        .read(accountMergeApiProvider)
        .completeMerge(merge.ticket);
    if (outcome == MergeOutcome.unavailable) return false;
    await pending.clear();
    try {
      await ref.read(purchaseCoordinatorProvider).reconcile();
      ref.invalidate(purchasedProductsProvider);
    } on Object {
      // Offline since: the next start-up reconciles.
    }
    await ref.read(cloudSyncProvider).sync();
    return true;
  }

  /// Saves everything to the account, then starts again as a new guest on
  /// this iPhone. [force] gives up what the server doesn't accept yet (after
  /// [SignOutResult.unsaved] and the player's confirmation).
  Future<SignOutResult> signOut({bool force = false}) async {
    if (state.busy) return SignOutResult.offline;
    state = const AccountUiState(busy: true);
    try {
      final sync = ref.read(cloudSyncProvider);
      if (!await _finishMerge() || !await sync.sync()) {
        return SignOutResult.offline;
      }
      if (!force && await sync.unsentCount() > 0) return SignOutResult.unsaved;
      await sync.exclusive(_startAsNewGuest);
      return SignOutResult.signedOut;
    } finally {
      if (ref.mounted) state = const AccountUiState();
    }
  }

  /// Deletes the account on the server, then everything it left on this
  /// iPhone, and starts again as a new guest (docs/PHASE4_PLAN.md §1). The
  /// device is only cleared once the server confirmed. Sound, haptics,
  /// language and ad choices belong to the device and stay.
  Future<DeletionResult> deleteAccount() async {
    if (state.busy) return DeletionResult.cancelled;
    state = const AccountUiState(busy: true);
    try {
      // A guest still waiting to be merged would survive the deletion.
      if (!await _finishMerge()) return DeletionResult.failed;
      // No sync meanwhile: it could write to the account being deleted.
      return await ref.read(cloudSyncProvider).exclusive(() async {
        final result = await _deleteOnServer();
        if (result == DeletionResult.deleted ||
            result == DeletionResult.deletedAppleAccessRemains) {
          await _startAsNewGuest();
        }
        return result;
      });
    } finally {
      if (ref.mounted) state = const AccountUiState();
    }
  }

  Future<DeletionResult> _deleteOnServer() async {
    final auth = ref.read(authServiceProvider);
    final account = auth.current;
    if (account == null) return DeletionResult.failed;
    String? code;
    if (account.appleLinked) {
      switch (await auth.confirmWithApple()) {
        case AppleConfirmed(:final authorizationCode):
          code = authorizationCode;
        case AppleConfirmationCancelled():
          return DeletionResult.cancelled;
        case AccountAlreadyDeleted():
          return DeletionResult.deleted;
        case AppleConfirmationFailed():
          return DeletionResult.failed;
      }
    }
    final outcome = await ref
        .read(accountDeletionApiProvider)
        .deleteAccount(appleAuthorizationCode: code);
    return switch (outcome) {
      AccountDeletionOutcome.deleted => DeletionResult.deleted,
      AccountDeletionOutcome.deletedAppleAccessRemains =>
        DeletionResult.deletedAppleAccessRemains,
      AccountDeletionOutcome.failed => DeletionResult.failed,
    };
  }

  Future<void> _startAsNewGuest() async {
    // Signed out first: nothing below can be written for the old account.
    await ref.read(authServiceProvider).signOut();
    await ref.read(appDatabaseProvider).clearAll();
    await ref.read(levelProgressControllerProvider.notifier).reset();
    await ref.read(bestScoreControllerProvider.notifier).reset();
    await ref.read(playerStatsControllerProvider.notifier).reset();
    await ref.read(dailyRewardControllerProvider.notifier).reset();
    await ref.read(equippedSkinProvider.notifier).reset();
    await ref.read(linkPromptRepositoryProvider).clear();
    await ref.read(progressSyncRepositoryProvider).clear();
    ref
      ..invalidate(purchasedProductsProvider)
      ..invalidate(linkPromptReasonProvider)
      ..invalidate(authUidProvider)
      ..invalidate(accountInfoProvider);
  }

  /// The suggestion was shown (or dismissed): not again for a week.
  Future<void> recordPromptShown() async {
    await ref
        .read(linkPromptRepositoryProvider)
        .recordPrompt(ref.read(clockProvider)());
    if (ref.mounted) ref.invalidate(linkPromptReasonProvider);
  }
}
