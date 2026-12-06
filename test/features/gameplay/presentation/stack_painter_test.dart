import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:neon_tower/features/gameplay/domain/game_rules.dart';
import 'package:neon_tower/features/gameplay/presentation/game_controller.dart';
import 'package:neon_tower/features/gameplay/presentation/stack_painter.dart';
import 'package:neon_tower/shared/theme/neon_colors.dart';

import '../domain/sim_helpers.dart';

void main() {
  void paintOnce(GameController controller) {
    final recorder = PictureRecorder();
    StackPainter(
      controller,
      palette: NeonColors.blockCycle,
    ).paint(Canvas(recorder), const Size(393, 852));
    recorder.endRecording().dispose();
  }

  test('paints every phase of a tall run without errors', () {
    final controller = GameController(rules: const GameRules(), seed: 3);
    paintOnce(controller); // ready
    controller.tap();
    for (var i = 0; i < 250; i++) {
      tapPerfect(controller.simulation);
      if (i % 25 == 0) {
        controller.advance(1 / 60);
        paintOnce(controller);
      }
    }
    // Trimmed drop + falling piece + particles + flash.
    tapAtOffset(controller.simulation, 5);
    controller.advance(1 / 60);
    paintOnce(controller);
    expect(controller.simulation.height, 251);
    controller.dispose();
  });
}
