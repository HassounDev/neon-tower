import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../infrastructure/storage/shared_preferences_provider.dart';
import '../data/shared_prefs_best_score_repository.dart';
import '../domain/infinity_mode.dart';

final bestScoreRepositoryProvider = Provider<BestScoreRepository>(
  (ref) => SharedPrefsBestScoreRepository(ref.watch(sharedPreferencesProvider)),
);

final bestScoreControllerProvider = NotifierProvider<BestScoreController, int>(
  BestScoreController.new,
);

/// Best Infinity score.
class BestScoreController extends Notifier<int> {
  @override
  int build() => ref.watch(bestScoreRepositoryProvider).load();

  /// Back to a new player's state (account deletion).
  Future<void> reset() async {
    state = 0;
    await ref.read(bestScoreRepositoryProvider).save(state);
  }

  /// Returns whether [score] is a new best (and saves it).
  Future<bool> record(int score) async {
    if (score <= state) return false;
    state = score;
    await ref.read(bestScoreRepositoryProvider).save(score);
    return true;
  }
}
