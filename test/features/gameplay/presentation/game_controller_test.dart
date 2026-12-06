import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:neon_tower/features/gameplay/domain/game_event.dart';
import 'package:neon_tower/features/gameplay/domain/game_rules.dart';
import 'package:neon_tower/features/gameplay/domain/run_result.dart';
import 'package:neon_tower/features/gameplay/domain/stack_simulation.dart';
import 'package:neon_tower/features/gameplay/presentation/effects/particle_system.dart';
import 'package:neon_tower/features/gameplay/presentation/game_controller.dart';

/// Every drop is perfect: the tolerance covers the whole playfield.
const alwaysPerfect = GameRules(perfectTolerance: 200, targetHeight: 3);

void main() {
  group('ParticleSystem', () {
    test('bursts, moves, fades and dies', () {
      final system = ParticleSystem(random: Random(1));
      system.burst(x: 0, y: 0, count: 10, colorIndex: 2, spread: 10);
      expect(system.particles, hasLength(10));
      final p = system.particles.first;
      final y0 = p.y;
      system.step(0.05);
      expect(p.y, isNot(y0));
      expect(p.strength, lessThan(1));
      for (var i = 0; i < 100; i++) {
        system.step(0.02);
      }
      expect(system.particles, isEmpty);
    });

    test('never exceeds its capacity', () {
      final system = ParticleSystem(random: Random(1), capacity: 50);
      for (var i = 0; i < 10; i++) {
        system.burst(x: 0, y: 0, count: 20, colorIndex: 0);
      }
      expect(system.particles, hasLength(50));
    });
  });

  group('GameController', () {
    test('runs fixed steps from frame time and repaints', () {
      final controller = GameController(rules: const GameRules(), seed: 1)
        ..tap();
      final before = controller.simulation.moving!.center;
      controller.advance(1 / 60);
      expect(controller.repaint.value, 1);
      expect(controller.simulation.moving!.center, isNot(before));
      controller.dispose();
    });

    test('HUD follows score, combo and perfects', () {
      final controller = GameController(rules: alwaysPerfect, seed: 1);
      expect(controller.hud.value.phase, GamePhase.ready);
      controller
        ..tap()
        ..advance(0.2)
        ..tap();
      final hud = controller.hud.value;
      expect(hud.phase, GamePhase.playing);
      expect(hud.height, 1);
      expect(hud.combo, 1);
      expect(hud.perfectTick, 1);
      expect(hud.score, 2);
      expect(controller.flash, 1);
      expect(controller.particles.particles, isNotEmpty);
      controller.dispose();
    });

    test('forwards events and reports the result once, after a delay', () {
      final events = <GameEvent>[];
      final results = <RunResult>[];
      final controller = GameController(
        rules: alwaysPerfect,
        seed: 1,
        onEvents: events.addAll,
        onFinished: results.add,
        finishDelay: 0.5,
      );
      controller.tap();
      for (var i = 0; i < 3; i++) {
        controller
          ..advance(0.1)
          ..tap();
      }
      expect(controller.isOver, isTrue);
      expect(events.whereType<TargetReached>(), hasLength(1));
      // Frames of 50 ms (long frames are capped by the fixed timestep).
      for (var i = 0; i < 4; i++) {
        controller.advance(0.05);
      }
      expect(results, isEmpty, reason: 'pieces still settling');
      for (var i = 0; i < 20; i++) {
        controller.advance(0.05);
      }
      expect(results, hasLength(1));
      expect(results.single.completed, isTrue);
      expect(results.single.height, 3);
      controller.dispose();
    });
  });
}
