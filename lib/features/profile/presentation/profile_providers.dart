import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../infrastructure/storage/shared_preferences_provider.dart';
import '../../gameplay/domain/run_result.dart';
import '../data/shared_prefs_player_stats_repository.dart';
import '../domain/player_stats.dart';

final playerStatsRepositoryProvider = Provider<PlayerStatsRepository>(
  (ref) =>
      SharedPrefsPlayerStatsRepository(ref.watch(sharedPreferencesProvider)),
);

final playerStatsControllerProvider =
    NotifierProvider<PlayerStatsController, PlayerStats>(
      PlayerStatsController.new,
    );

class PlayerStatsController extends Notifier<PlayerStats> {
  @override
  PlayerStats build() => ref.watch(playerStatsRepositoryProvider).load();

  /// Back to a new player's state (account deletion).
  Future<void> reset() async {
    state = PlayerStats.zero;
    await ref.read(playerStatsRepositoryProvider).save(state);
  }

  /// Adds a finished run (any mode).
  Future<void> record(RunResult run) async {
    state = state.withRun(run);
    await ref.read(playerStatsRepositoryProvider).save(state);
  }
}
