import 'package:flutter_test/flutter_test.dart';
import 'package:neon_tower/features/gameplay/domain/run_result.dart';
import 'package:neon_tower/features/levels/data/shared_prefs_level_progress_repository.dart';
import 'package:neon_tower/features/levels/domain/level_catalog.dart';
import 'package:neon_tower/features/levels/presentation/levels_providers.dart';
import 'package:neon_tower/features/profile/data/shared_prefs_player_stats_repository.dart';
import 'package:neon_tower/features/profile/domain/player_stats.dart';
import 'package:neon_tower/features/profile/presentation/profile_providers.dart';

import '../../helpers/test_app.dart';

void main() {
  group('level progress repository', () {
    test('round-trips stars', () async {
      final prefs = await testPreferences();
      const progress = LevelProgress({'w1-l01': 3, 'w1-l02': 1});
      await SharedPrefsLevelProgressRepository(prefs).save(progress);
      expect(SharedPrefsLevelProgressRepository(prefs).load(), progress);
    });

    test('corrupted or invalid data reads as empty / sanitised', () async {
      expect(
        SharedPrefsLevelProgressRepository(
          await testPreferences({SharedPrefsLevelProgressRepository.key: '{x'}),
        ).load(),
        LevelProgress.empty,
      );
      expect(
        SharedPrefsLevelProgressRepository(
          await testPreferences({
            SharedPrefsLevelProgressRepository.key:
                '{"w1-l01": 7, "w1-l02": "3", "w1-l03": 0}',
          }),
        ).load(),
        const LevelProgress({'w1-l01': 3}),
      );
    });

    test('controller persists improvements only', () async {
      final prefs = await testPreferences();
      final container = testContainer(prefs);
      addTearDown(container.dispose);
      final controller = container.read(
        levelProgressControllerProvider.notifier,
      );
      expect(await controller.record('w1-l01', 2), isTrue);
      expect(await controller.record('w1-l01', 1), isFalse);
      expect(
        SharedPrefsLevelProgressRepository(prefs).load().starsOf('w1-l01'),
        2,
      );
    });
  });

  group('player stats', () {
    const run = RunResult(
      height: 12,
      score: 30,
      perfects: 5,
      maxCombo: 4,
      completed: false,
      duration: Duration(seconds: 20),
    );

    test('accumulate runs', () {
      final stats = PlayerStats.zero.withRun(run).withRun(run);
      expect(stats.runs, 2);
      expect(stats.blocks, 24);
      expect(stats.perfects, 10);
      expect(stats.bestCombo, 4);
      expect(stats.playTime, const Duration(seconds: 40));
      expect(stats.perfectRate, closeTo(10 / 24, 1e-9));
      expect(PlayerStats.zero.perfectRate, 0);
    });

    test('persist through the controller; bad data reads as zero', () async {
      final prefs = await testPreferences();
      final container = testContainer(prefs);
      addTearDown(container.dispose);
      await container.read(playerStatsControllerProvider.notifier).record(run);
      expect(
        SharedPrefsPlayerStatsRepository(prefs).load(),
        PlayerStats.zero.withRun(run),
      );
      expect(
        SharedPrefsPlayerStatsRepository(
          await testPreferences({SharedPrefsPlayerStatsRepository.key: '[]'}),
        ).load(),
        PlayerStats.zero,
      );
      expect(
        PlayerStats.fromJson(const {'runs': -3, 'blocks': 'x'}),
        PlayerStats.zero,
      );
    });
  });
}
