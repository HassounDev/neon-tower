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

/// The account's statistics: this installation and the others together.
class PlayerStatsController extends Notifier<PlayerStats> {
  @override
  PlayerStats build() {
    final repository = ref.watch(playerStatsRepositoryProvider);
    return repository.load() + repository.loadOthers();
  }

  /// This installation only (what it sends to the account).
  PlayerStats get own => ref.read(playerStatsRepositoryProvider).load();

  /// Takes over what the account played elsewhere.
  Future<void> adoptOthers(Map<String, Object?> json) async {
    final others = PlayerStats.fromJson(json);
    final repository = ref.read(playerStatsRepositoryProvider);
    await repository.saveOthers(others);
    if (ref.mounted) state = repository.load() + others;
  }

  /// Back to a new player's state (account deletion).
  Future<void> reset() async {
    state = PlayerStats.zero;
    await ref.read(playerStatsRepositoryProvider).save(state);
    await ref.read(playerStatsRepositoryProvider).saveOthers(state);
  }

  /// Adds a finished run (any mode).
  Future<void> record(RunResult run) async {
    final next = own.withRun(run);
    state = state.withRun(run);
    await ref.read(playerStatsRepositoryProvider).save(next);
  }
}
