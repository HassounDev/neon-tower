import 'package:flutter_test/flutter_test.dart';
import 'package:neon_tower/features/gameplay/domain/run_result.dart';
import 'package:neon_tower/features/gameplay/domain/stack_simulation.dart';
import 'package:neon_tower/features/levels/data/bundled_level_catalog.dart';
import 'package:neon_tower/features/levels/domain/level_catalog.dart';
import 'package:neon_tower/features/levels/domain/level_definition.dart';

import '../gameplay/domain/sim_helpers.dart';

RunResult run({required bool completed, int perfects = 0, int height = 10}) =>
    RunResult(
      height: height,
      score: 0,
      perfects: perfects,
      maxCombo: 0,
      completed: completed,
      duration: Duration.zero,
    );

void main() {
  final catalog = BundledLevelCatalog.build();

  group('bundled catalog', () {
    test('three worlds of ten levels with permanent ids', () {
      expect(catalog.worldCount, 3);
      expect(catalog.levels, hasLength(30));
      expect(catalog.levels.first.id, 'w1-l01');
      expect(catalog.levels.last.id, 'w3-l10');
      expect(catalog.maxStars, 90);
      for (var w = 1; w <= 3; w++) {
        expect(catalog.world(w).map((l) => l.number), [
          for (var n = 1; n <= 10; n++) n,
        ]);
      }
    });

    test('difficulty never decreases within a world', () {
      for (var w = 1; w <= 3; w++) {
        final levels = catalog.world(w);
        for (var i = 1; i < levels.length; i++) {
          final a = levels[i - 1];
          final b = levels[i];
          expect(b.targetHeight, greaterThanOrEqualTo(a.targetHeight));
          expect(b.baseSpeed, greaterThan(a.baseSpeed));
          expect(b.perfectTolerance, lessThanOrEqualTo(a.perfectTolerance));
          expect(b.startWidth, lessThanOrEqualTo(a.startWidth));
        }
      }
    });

    test('each world starts harder than the previous one began', () {
      for (var w = 2; w <= 3; w++) {
        expect(
          catalog.world(w).first.baseSpeed,
          greaterThan(catalog.world(w - 1).first.baseSpeed),
        );
      }
    });

    test('rules are valid and star goals reachable', () {
      for (final level in catalog.levels) {
        final rules = level.toRules();
        expect(rules.targetHeight, level.targetHeight);
        expect(rules.startWidth, level.startWidth);
        expect(level.threeStarPerfects, lessThanOrEqualTo(level.targetHeight));
        expect(level.twoStarPerfects, lessThan(level.threeStarPerfects));
      }
    });

    test('every level is winnable with three stars by a perfect player', () {
      for (final level in catalog.levels) {
        final sim = StackSimulation(rules: level.toRules(), seed: 3)..tap();
        while (!sim.phase.isOver) {
          tapPerfect(sim);
        }
        expect(sim.phase, GamePhase.completed, reason: level.id);
        expect(level.starsFor(sim.result), 3, reason: level.id);
      }
    });
  });

  group('stars', () {
    final level = catalog.byId('w1-l01')!;

    test('failing gives none; completing gives 1–3 by perfects', () {
      expect(level.starsFor(run(completed: false, perfects: 99)), 0);
      expect(level.starsFor(run(completed: true)), 1);
      expect(
        level.starsFor(run(completed: true, perfects: level.twoStarPerfects)),
        2,
      );
      expect(
        level.starsFor(run(completed: true, perfects: level.threeStarPerfects)),
        3,
      );
    });
  });

  group('progress and unlocks', () {
    test('only the first level is open at first', () {
      const progress = LevelProgress.empty;
      expect(progress.isUnlocked(catalog, 'w1-l01'), isTrue);
      expect(progress.isUnlocked(catalog, 'w1-l02'), isFalse);
      expect(progress.isUnlocked(catalog, 'nope'), isFalse);
      expect(progress.nextToPlay(catalog), 'w1-l01');
    });

    test('completing a level opens the next one, across worlds', () {
      var progress = LevelProgress.empty;
      for (final level in catalog.world(1)) {
        progress = progress.withResult(level.id, 1);
      }
      expect(progress.isUnlocked(catalog, 'w2-l01'), isTrue);
      expect(progress.isUnlocked(catalog, 'w2-l02'), isFalse);
      expect(progress.nextToPlay(catalog), 'w2-l01');
      expect(progress.starsInWorld(catalog, 1), 10);
    });

    test('stars only improve', () {
      final progress = LevelProgress.empty
          .withResult('w1-l01', 2)
          .withResult('w1-l01', 1)
          .withResult('w1-l01', 0);
      expect(progress.starsOf('w1-l01'), 2);
      expect(progress.withResult('w1-l01', 3).starsOf('w1-l01'), 3);
      expect(progress.totalStars, 2);
    });

    test('next level in play order', () {
      expect(catalog.next('w1-l10')?.id, 'w2-l01');
      expect(catalog.next('w3-l10'), isNull);
    });

    test('ids are zero-padded', () {
      expect(LevelDefinition.idFor(2, 7), 'w2-l07');
    });
  });
}
