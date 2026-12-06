import 'package:flutter_test/flutter_test.dart';
import 'package:neon_tower/features/gameplay/domain/game_event.dart';
import 'package:neon_tower/features/gameplay/domain/game_rules.dart';
import 'package:neon_tower/features/gameplay/domain/stack_simulation.dart';

import 'sim_helpers.dart';

void main() {
  const rules = GameRules();

  StackSimulation started({GameRules r = rules, int seed = 1}) {
    final sim = StackSimulation(rules: r, seed: seed)..tap();
    sim.drainEvents();
    return sim;
  }

  group('start', () {
    test('waits for the first tap with only the base platform', () {
      final sim = StackSimulation(rules: rules, seed: 1);
      expect(sim.phase, GamePhase.ready);
      expect(sim.height, 0);
      expect(sim.moving, isNull);
      expect(sim.top.width, rules.startWidth);
      expect(sim.top.center, 0);
    });

    test('first tap starts the run and spawns a block at the edge', () {
      final sim = StackSimulation(rules: rules, seed: 1)..tap();
      expect(sim.phase, GamePhase.playing);
      expect(sim.drainEvents(), [isA<RunStarted>()]);
      final moving = sim.moving!;
      expect(moving.width, rules.startWidth);
      expect(moving.level, 1);
      expect(moving.center.abs(), greaterThan(rules.travel * 0.8));
    });

    test('time does not pass before the run starts', () {
      final sim = StackSimulation(rules: rules, seed: 1)..step(1);
      expect(sim.elapsed, 0);
      expect(sim.moving, isNull);
    });
  });

  group('movement', () {
    test('moves at the rule speed and bounces inside the travel range', () {
      final sim = started();
      final before = sim.moving!.center;
      sim.step(0.1);
      expect(
        (sim.moving!.center - before).abs(),
        closeTo(rules.speedAt(0) * 0.1, 1e-9),
      );
      for (var i = 0; i < 2000; i++) {
        sim.step(testStep);
        expect(
          sim.moving!.center.abs(),
          lessThanOrEqualTo(rules.travel + 1e-9),
        );
      }
    });

    test('speed grows with height up to the cap', () {
      expect(rules.speedAt(0), rules.baseSpeed);
      expect(rules.speedAt(10), rules.baseSpeed + 10 * rules.speedPerBlock);
      expect(rules.speedAt(10000), rules.maxSpeed);
    });
  });

  group('drop', () {
    test('perfect drop snaps exactly and keeps the width', () {
      final sim = started();
      tapPerfect(sim);
      expect(sim.height, 1);
      expect(sim.top.left, sim.stack[0].left);
      expect(sim.top.width, rules.startWidth);
      final event = sim.drainEvents().single as BlockPlaced;
      expect(event.perfect, isTrue);
      expect(event.combo, 1);
      expect(event.points, 2); // 1 + combo bonus 1
      expect(sim.falling, isEmpty);
    });

    test('misaligned drop trims the block and drops the overhang', () {
      final sim = started();
      tapAtOffset(sim, 10);
      final placed = sim.top;
      final base = sim.stack[0];
      expect(placed.left, closeTo(base.left + 10, 0.5));
      expect(placed.right, closeTo(base.right, 1e-9));
      expect(placed.width, closeTo(rules.startWidth - 10, 0.5));
      final event = sim.drainEvents().whereType<BlockPlaced>().single;
      expect(event.perfect, isFalse);
      expect(event.points, 1);
      expect(
        event.cutWidth + event.placedWidth,
        closeTo(rules.startWidth, 1e-9),
      );
      final piece = sim.falling.single;
      expect(piece.left, closeTo(base.right, 1e-9));
      expect(piece.width, closeTo(event.cutWidth, 1e-9));
      expect(piece.velocityX, greaterThan(0), reason: 'falls on its side');
    });

    test('overhang on the left falls to the left', () {
      final sim = started();
      tapAtOffset(sim, -12);
      expect(sim.top.left, sim.stack[0].left);
      expect(sim.falling.single.velocityX, lessThan(0));
    });

    test('the next block has the width of the new top', () {
      final sim = started();
      tapAtOffset(sim, 10);
      expect(sim.moving!.width, sim.top.width);
      expect(sim.moving!.level, 2);
    });

    test('missing the tower ends the run', () {
      // A narrow tower: the moving block starts fully beside it.
      final sim = started(r: const GameRules(startWidth: 6));
      sim.tap();
      expect(sim.phase, GamePhase.failed);
      expect(sim.moving, isNull);
      expect(sim.height, 0);
      expect(sim.drainEvents(), [isA<RunFailed>()]);
      expect(sim.falling, hasLength(1));
      sim.tap(); // ignored once over
      expect(sim.phase, GamePhase.failed);
    });
  });

  group('combo and score', () {
    test('perfect bonus grows with the combo up to the cap', () {
      final sim = started();
      final points = <int>[];
      for (var i = 0; i < 7; i++) {
        tapPerfect(sim);
        points.addAll(
          sim.drainEvents().whereType<BlockPlaced>().map((e) => e.points),
        );
      }
      expect(points, [2, 3, 4, 5, 6, 6, 6]); // cap 5
      expect(sim.score, points.reduce((a, b) => a + b));
      expect(sim.maxCombo, 7);
      expect(sim.perfects, 7);
    });

    test('a misaligned drop resets the combo', () {
      final sim = started();
      tapPerfect(sim);
      tapPerfect(sim);
      tapAtOffset(sim, 8);
      expect(sim.combo, 0);
      expect(sim.maxCombo, 2);
      tapPerfect(sim);
      expect(sim.combo, 1);
    });

    test('every third consecutive perfect regrows a trimmed tower', () {
      final sim = started();
      tapAtOffset(sim, 10);
      final trimmed = sim.top.width;
      sim.drainEvents();
      tapPerfect(sim);
      tapPerfect(sim);
      expect(sim.top.width, trimmed);
      tapPerfect(sim);
      expect(sim.top.width, closeTo(trimmed + rules.growthAmount, 1e-9));
      expect(sim.drainEvents().whereType<TowerRegrew>(), hasLength(1));
    });

    test('regrowth never exceeds the start width', () {
      final sim = started();
      for (var i = 0; i < 6; i++) {
        tapPerfect(sim);
      }
      expect(sim.top.width, rules.startWidth);
      expect(sim.drainEvents().whereType<TowerRegrew>(), isEmpty);
    });
  });

  group('levels', () {
    test('reaching the target completes the run', () {
      final sim = started(r: const GameRules(targetHeight: 3));
      tapPerfect(sim);
      tapAtOffset(sim, 5);
      expect(sim.phase, GamePhase.playing);
      tapPerfect(sim);
      expect(sim.phase, GamePhase.completed);
      expect(sim.moving, isNull);
      expect(sim.drainEvents().last, isA<TargetReached>());
      final result = sim.result;
      expect(result.completed, isTrue);
      expect(result.height, 3);
      expect(result.perfects, 2);
    });

    test('endless rules never complete', () {
      final sim = started();
      for (var i = 0; i < 40; i++) {
        tapPerfect(sim);
      }
      expect(sim.phase, GamePhase.playing);
      expect(sim.height, 40);
    });
  });

  group('camera and falling pieces', () {
    test('camera stays at the ground for a short tower, then follows', () {
      final sim = started();
      for (var i = 0; i < 3; i++) {
        tapPerfect(sim);
      }
      sim.step(2);
      expect(sim.cameraY, 0);
      for (var i = 0; i < 20; i++) {
        tapPerfect(sim);
      }
      for (var i = 0; i < 600; i++) {
        sim.step(testStep);
      }
      final expected =
          sim.bottomOf(sim.stack.length) -
          StackSimulation.cameraLeadBlocks * rules.blockHeight;
      expect(sim.cameraY, closeTo(expected, 0.5));
    });

    test('falling pieces fall and are removed below the view', () {
      final sim = started();
      tapAtOffset(sim, 10);
      final piece = sim.falling.single;
      final start = piece.bottom;
      sim.step(0.2);
      expect(piece.bottom, lessThan(start));
      for (var i = 0; i < 600; i++) {
        sim.step(testStep);
      }
      expect(sim.falling, isEmpty);
    });
  });

  group('second chance', () {
    test('continues a failed run once, keeping score and tower', () {
      final sim = started(r: const GameRules(startWidth: 6));
      sim.tap(); // miss
      expect(sim.canRevive, isTrue);
      sim.drainEvents();
      sim.revive();
      expect(sim.phase, GamePhase.playing);
      expect(sim.revived, isTrue);
      expect(sim.moving, isNotNull);
      expect(sim.drainEvents(), [isA<RunRevived>()]);
      sim.tap(); // misses again
      expect(sim.phase, GamePhase.failed);
      expect(sim.canRevive, isFalse, reason: 'at most once per run');
      sim.revive();
      expect(sim.phase, GamePhase.failed);
      expect(sim.result.revived, isTrue);
    });

    test('is impossible while playing or after completing', () {
      final sim = started(r: const GameRules(targetHeight: 1));
      expect(sim.canRevive, isFalse);
      tapPerfect(sim);
      expect(sim.phase, GamePhase.completed);
      sim.revive();
      expect(sim.phase, GamePhase.completed);
      expect(sim.result.revived, isFalse);
    });
  });

  test('deterministic: same seed and same tap steps give the same run', () {
    StackSimulation play(int seed) {
      final sim = StackSimulation(rules: rules, seed: seed)..tap();
      // Taps at fixed step counts, whatever happens.
      for (var round = 0; round < 25 && !sim.phase.isOver; round++) {
        for (var i = 0; i < 37 + round * 3; i++) {
          sim.step(testStep);
        }
        sim.tap();
      }
      return sim;
    }

    final a = play(42);
    final b = play(42);
    expect(a.result, b.result);
    expect(a.stack, b.stack);
    final c = play(7);
    expect(c.stack, isNot(a.stack), reason: 'the seed changes the run');
  });
}
