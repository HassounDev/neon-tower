import 'package:neon_tower/features/gameplay/domain/stack_simulation.dart';

const testStep = 1 / 120;

/// Steps [sim] until [condition] holds; fails after [maxSteps].
void stepUntil(
  StackSimulation sim,
  bool Function(StackSimulation) condition, {
  int maxSteps = 20000,
}) {
  for (var i = 0; i < maxSteps; i++) {
    if (condition(sim)) return;
    sim.step(testStep);
  }
  throw StateError('condition not reached in $maxSteps steps');
}

/// Waits until the moving block is aligned within the perfect tolerance, then
/// taps: a guaranteed Perfect Stack.
void tapPerfect(StackSimulation sim) {
  stepUntil(
    sim,
    (s) =>
        (s.moving!.left - s.top.left).abs() <= s.rules.perfectTolerance * 0.5,
  );
  sim.tap();
}

/// Waits until the moving block is offset by about [offset] units from the
/// block below (sign = side), then taps.
void tapAtOffset(StackSimulation sim, double offset) {
  stepUntil(sim, (s) {
    final current = s.moving!.left - s.top.left;
    return (current - offset).abs() <= 0.4;
  });
  sim.tap();
}
