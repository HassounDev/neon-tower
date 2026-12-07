import 'dart:math';

import 'package:flutter/foundation.dart';

import '../domain/fixed_timestep.dart';
import '../domain/game_event.dart';
import '../domain/game_rules.dart';
import '../domain/run_result.dart';
import '../domain/stack_simulation.dart';
import 'effects/particle_system.dart';

/// What the HUD shows; changes only on game events, not every frame.
@immutable
class HudState {
  const HudState({
    required this.phase,
    required this.score,
    required this.height,
    required this.combo,
    required this.perfectTick,
  });

  final GamePhase phase;
  final int score;
  final int height;
  final int combo;

  /// Increments on every perfect (re-triggers the "Perfect" pop-up).
  final int perfectTick;

  @override
  bool operator ==(Object other) =>
      other is HudState &&
      other.phase == phase &&
      other.score == score &&
      other.height == height &&
      other.combo == combo &&
      other.perfectTick == perfectTick;

  @override
  int get hashCode => Object.hash(phase, score, height, combo, perfectTick);
}

/// Drives one run: fixed-step simulation, visual effects and the HUD.
///
/// Per-frame state is read directly by the painter ([repaint] ticks each
/// frame); only the [hud] notifier rebuilds widgets, and only when it changes.
class GameController {
  GameController({
    required this.rules,
    required int seed,
    this.onEvents,
    this.onFinished,
    this.finishDelay = 0.9,
  }) : simulation = StackSimulation(rules: rules, seed: seed),
       particles = ParticleSystem(random: Random(seed ^ 0x5eed)) {
    hud = ValueNotifier(_hudState());
  }

  final GameRules rules;
  final StackSimulation simulation;
  final ParticleSystem particles;
  final _timestep = FixedTimestep();

  /// Game events, for sound and haptics.
  final void Function(List<GameEvent> events)? onEvents;

  /// Called once, [finishDelay] seconds after the run ends (lets the last
  /// pieces fall before the result panel appears).
  final void Function(RunResult result)? onFinished;
  final double finishDelay;

  /// Increments every rendered frame.
  final repaint = ValueNotifier<int>(0);
  late final ValueNotifier<HudState> hud;

  /// Perfect Stack outline flash, 1 → 0.
  double flash = 0;

  int _perfectTick = 0;
  double _overFor = 0;
  bool _reported = false;

  bool get isOver => simulation.phase.isOver;

  void tap() {
    simulation.tap();
    _consumeEvents();
  }

  /// Second Chance: continues a failed run (once); the result will be
  /// reported again when the continued run ends.
  void revive() {
    if (!simulation.canRevive) return;
    simulation.revive();
    _overFor = 0;
    _reported = false;
    _consumeEvents();
  }

  /// Advances by [seconds] of real time.
  void advance(double seconds) {
    final steps = _timestep.advance(seconds);
    for (var i = 0; i < steps; i++) {
      simulation.step(_timestep.step);
      particles.step(_timestep.step);
      flash = max(0, flash - _timestep.step * 2.5);
      if (isOver) _overFor += _timestep.step;
    }
    _consumeEvents();
    if (isOver && !_reported && _overFor >= finishDelay) {
      _reported = true;
      onFinished?.call(simulation.result);
    }
    if (steps > 0) repaint.value++;
  }

  void _consumeEvents() {
    final events = simulation.drainEvents();
    if (events.isEmpty) return;
    for (final event in events) {
      switch (event) {
        case BlockPlaced(:final perfect, :final center, :final level):
          final top = simulation.bottomOf(level + 1);
          if (perfect) {
            _perfectTick++;
            flash = 1;
            particles.burst(
              x: center,
              y: top,
              count: 18 + 4 * min(simulation.combo, 5),
              colorIndex: level,
              spread: simulation.top.width,
              speed: 55,
            );
          } else {
            particles.burst(
              x: center,
              y: top,
              count: 8,
              colorIndex: level,
              spread: simulation.top.width,
              speed: 25,
            );
          }
        case TargetReached():
          particles.burst(
            x: 0,
            y: simulation.bottomOf(simulation.stack.length),
            count: 60,
            colorIndex: simulation.height,
            spread: rules.worldWidth * 0.6,
            speed: 90,
          );
        case RunRevived(:final width):
          // Second Chance: the widened platform lights up.
          flash = 1;
          particles.burst(
            x: simulation.top.center,
            y: simulation.bottomOf(simulation.stack.length),
            count: 30,
            colorIndex: simulation.height,
            spread: width,
            speed: 60,
          );
        case RunStarted() || TowerRegrew() || RunFailed():
          break;
      }
    }
    hud.value = _hudState();
    onEvents?.call(events);
  }

  HudState _hudState() => HudState(
    phase: simulation.phase,
    score: simulation.score,
    height: simulation.height,
    combo: simulation.combo,
    perfectTick: _perfectTick,
  );

  void dispose() {
    repaint.dispose();
    hud.dispose();
  }
}
