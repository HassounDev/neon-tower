import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/time/clock.dart';
import '../../../infrastructure/auth/auth_service.dart';
import '../../../infrastructure/storage/shared_preferences_provider.dart';
import '../../levels/presentation/levels_providers.dart';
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

/// The Account screen's state: whether a link is in progress and its last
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

  /// The suggestion was shown (or dismissed): not again for a week.
  Future<void> recordPromptShown() async {
    await ref
        .read(linkPromptRepositoryProvider)
        .recordPrompt(ref.read(clockProvider)());
    if (ref.mounted) ref.invalidate(linkPromptReasonProvider);
  }
}
