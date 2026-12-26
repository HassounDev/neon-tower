import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../infrastructure/storage/shared_preferences_provider.dart';
import '../data/bundled_level_catalog.dart';
import '../data/shared_prefs_level_progress_repository.dart';
import '../domain/level_catalog.dart';

// --- Dependencies ----------------------------------------------------------

final levelCatalogProvider = Provider<LevelCatalog>(
  (ref) => BundledLevelCatalog.build(),
);

final levelProgressRepositoryProvider = Provider<LevelProgressRepository>(
  (ref) =>
      SharedPrefsLevelProgressRepository(ref.watch(sharedPreferencesProvider)),
);

// --- State -----------------------------------------------------------------

final levelProgressControllerProvider =
    NotifierProvider<LevelProgressController, LevelProgress>(
      LevelProgressController.new,
    );

/// Saved stars; a better result replaces the old one, a worse one is ignored.
class LevelProgressController extends Notifier<LevelProgress> {
  @override
  LevelProgress build() => ref.watch(levelProgressRepositoryProvider).load();

  /// Back to a new player's state (account deletion).
  Future<void> reset() async {
    state = LevelProgress.empty;
    await ref.read(levelProgressRepositoryProvider).save(state);
  }

  /// Takes over the better results of the account.
  Future<void> adopt(Map<String, int> stars) async {
    final next = stars.entries.fold(
      state,
      (progress, e) => progress.withResult(e.key, e.value),
    );
    if (next == state) return;
    state = next;
    await ref.read(levelProgressRepositoryProvider).save(next);
  }

  /// Returns whether the stars improved.
  Future<bool> record(String levelId, int stars) async {
    final next = state.withResult(levelId, stars);
    if (next == state) return false;
    state = next;
    await ref.read(levelProgressRepositoryProvider).save(next);
    return true;
  }
}
