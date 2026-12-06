import 'package:flutter_test/flutter_test.dart';
import 'package:neon_tower/features/gameplay/domain/fixed_timestep.dart';

void main() {
  test('60 Hz frames run two 120 Hz steps each', () {
    final clock = FixedTimestep();
    final steps = [for (var i = 0; i < 60; i++) clock.advance(1 / 60)];
    expect(steps.reduce((a, b) => a + b), anyOf(119, 120));
  });

  test('leftover time carries over to the next frame', () {
    final clock = FixedTimestep(step: 0.01);
    expect(clock.advance(0.004), 0);
    expect(clock.advance(0.007), 1);
  });

  test('a long stall is capped instead of spiralling', () {
    final clock = FixedTimestep(step: 0.01, maxStepsPerFrame: 5);
    expect(clock.advance(3), 5);
    expect(clock.advance(0.01), 1, reason: 'accumulator was reset');
  });

  test('zero or negative time runs nothing', () {
    final clock = FixedTimestep();
    expect(clock.advance(0), 0);
    expect(clock.advance(-1), 0);
  });
}
