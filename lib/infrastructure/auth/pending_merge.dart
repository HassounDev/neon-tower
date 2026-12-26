import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../storage/shared_preferences_provider.dart';

/// A guest account waiting to be merged into the Apple account the player
/// switched to (docs/PHASE4_PLAN.md §2).
class PendingMerge {
  const PendingMerge({required this.guestUid, required this.ticket});

  final String guestUid;

  /// Single-use proof, given by the server to the guest.
  final String ticket;
}

/// The unfinished merge, if any. Saved before the account changes: nobody can
/// sign in as the guest again, so a lost ticket would strand its purchases.
final pendingMergeProvider =
    NotifierProvider<PendingMergeController, PendingMerge?>(
      PendingMergeController.new,
    );

class PendingMergeController extends Notifier<PendingMerge?> {
  static const key = 'account.pendingMerge';

  @override
  PendingMerge? build() {
    final saved = ref.read(sharedPreferencesProvider).get(key);
    return saved is List && saved.length == 2
        ? PendingMerge(guestUid: '${saved[0]}', ticket: '${saved[1]}')
        : null;
  }

  Future<void> save(PendingMerge merge) async {
    await ref.read(sharedPreferencesProvider).setStringList(key, [
      merge.guestUid,
      merge.ticket,
    ]);
    if (ref.mounted) state = merge;
  }

  Future<void> clear() async {
    await ref.read(sharedPreferencesProvider).remove(key);
    if (ref.mounted) state = null;
  }
}
