import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/time/clock.dart';
import '../../../infrastructure/auth/auth_service.dart';
import '../../../infrastructure/backend/account_deletion_api.dart';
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

/// How a deletion request ended.
enum DeletionResult { deleted, deletedAppleAccessRemains, cancelled, failed }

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

  /// Deletes the account on the server, then everything it left on this
  /// iPhone, and starts again as a new guest (docs/PHASE4_PLAN.md §1). The
  /// device is only cleared once the server confirmed. Sound, haptics,
  /// language and ad choices belong to the device and stay.
  Future<DeletionResult> deleteAccount() async {
    if (state.busy) return DeletionResult.cancelled;
    state = const AccountUiState(busy: true);
    try {
      final result = await _deleteOnServer();
      if (result == DeletionResult.deleted ||
          result == DeletionResult.deletedAppleAccessRemains) {
        await _startAsNewGuest();
      }
      return result;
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
