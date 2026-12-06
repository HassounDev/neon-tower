import 'dart:math';

import 'package:flutter/rendering.dart';

import '../../../shared/theme/neon_colors.dart';
import '../domain/block.dart';
import 'game_controller.dart';

/// Draws the tower from the controller's current state. Repaints on
/// [GameController.repaint] without rebuilding any widget.
class StackPainter extends CustomPainter {
  StackPainter(this.controller, {required this.palette})
    : super(repaint: controller.repaint);

  final GameController controller;

  /// Block colours, cycled up the tower.
  final List<Color> palette;

  /// The ground line sits at this fraction of the height.
  static const groundFraction = 0.8;

  /// Only the top blocks get the (costly) blurred glow.
  static const glowingBlocks = 12;

  static const _glow = MaskFilter.blur(BlurStyle.normal, 7);

  Color _color(int level) => palette[level % palette.length];

  @override
  void paint(Canvas canvas, Size size) {
    final sim = controller.simulation;
    final rules = sim.rules;
    final scale = size.width / rules.worldWidth;
    final ground = size.height * groundFraction;
    final camera = sim.cameraY;
    double sx(double x) => size.width / 2 + x * scale;
    double sy(double y) => ground - (y - camera) * scale;

    _paintGrid(canvas, size, scale, camera, ground, rules.blockHeight);

    // Base pillar: from the platform down past the screen.
    final base = sim.stack.first;
    final pillar = Rect.fromLTRB(
      sx(base.left),
      sy(0),
      sx(base.right),
      max(size.height, sy(0)) + 2,
    );
    canvas.drawRect(pillar, Paint()..color = NeonColors.surfaceRaised);
    canvas.drawLine(
      pillar.topLeft,
      pillar.topRight,
      Paint()
        ..color = NeonColors.violet
        ..strokeWidth = 2,
    );

    // Visible blocks only.
    final stack = sim.stack;
    final h = rules.blockHeight;
    // First level whose top can be on screen (the view starts at the camera,
    // minus a margin for the space below the ground line).
    final belowGround = (size.height - ground) / scale;
    final first = max(1, ((camera - belowGround) / h).floor());
    for (var i = first; i < stack.length; i++) {
      final block = stack[i];
      final rect = _rect(block, sim.bottomOf(i), h, sx, sy);
      if (rect.top > size.height || rect.bottom < 0) continue;
      _paintBlock(
        canvas,
        rect,
        _color(i),
        glow: i >= stack.length - glowingBlocks,
      );
    }

    // Perfect Stack flash around the top block.
    if (controller.flash > 0 && stack.length > 1) {
      final top = _rect(sim.top, sim.bottomOf(stack.length - 1), h, sx, sy);
      final grow = (1 - controller.flash) * 6 * scale;
      canvas.drawRRect(
        RRect.fromRectAndRadius(top.inflate(grow), Radius.circular(2 * scale)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = NeonColors.textPrimary.withValues(alpha: controller.flash),
      );
    }

    final moving = sim.moving;
    if (moving != null) {
      final rect = _rect(moving, sim.bottomOf(moving.level), h, sx, sy);
      _paintBlock(canvas, rect, _color(moving.level), glow: true, bright: true);
    }

    for (final piece in sim.falling) {
      final rect = Rect.fromLTWH(
        sx(piece.left),
        sy(piece.bottom + h),
        piece.width * scale,
        h * scale,
      );
      canvas
        ..save()
        ..translate(rect.center.dx, rect.center.dy)
        ..rotate(piece.angle);
      _paintBlock(
        canvas,
        Rect.fromCenter(
          center: Offset.zero,
          width: rect.width,
          height: rect.height,
        ),
        _color(piece.level).withValues(alpha: 0.75),
        glow: false,
      );
      canvas.restore();
    }

    final spark = Paint();
    for (final p in controller.particles.particles) {
      spark.color = _color(p.colorIndex).withValues(alpha: p.strength);
      canvas.drawCircle(Offset(sx(p.x), sy(p.y)), p.size * scale * 0.5, spark);
    }
  }

  Rect _rect(
    Block block,
    double bottom,
    double height,
    double Function(double) sx,
    double Function(double) sy,
  ) => Rect.fromLTRB(
    sx(block.left),
    sy(bottom + height),
    sx(block.right),
    sy(bottom),
  );

  void _paintBlock(
    Canvas canvas,
    Rect rect,
    Color color, {
    required bool glow,
    bool bright = false,
  }) {
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(3));
    if (glow) {
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = color.withValues(alpha: bright ? 0.8 : 0.5)
          ..maskFilter = _glow,
      );
    }
    canvas.drawRRect(
      rrect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: bright ? 1 : 0.95),
            Color.lerp(color, NeonColors.background, 0.45)!,
          ],
        ).createShader(rect),
    );
    // Bright top edge: the "neon tube".
    canvas.drawLine(
      Offset(rect.left + 2, rect.top + 1),
      Offset(rect.right - 2, rect.top + 1),
      Paint()
        ..color = NeonColors.textPrimary.withValues(alpha: 0.7)
        ..strokeWidth = 1.2,
    );
  }

  void _paintGrid(
    Canvas canvas,
    Size size,
    double scale,
    double camera,
    double ground,
    double blockHeight,
  ) {
    final line = Paint()
      ..color = NeonColors.violet.withValues(alpha: 0.12)
      ..strokeWidth = 1;
    // Horizontal lines every 4 blocks, scrolling with the camera (half speed
    // for parallax depth).
    final spacing = blockHeight * 4 * scale;
    final offset = (camera * scale * 0.5) % spacing;
    for (var y = ground + offset; y > 0; y -= spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
    for (var y = ground + offset + spacing; y < size.height; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
  }

  @override
  bool shouldRepaint(StackPainter oldDelegate) =>
      oldDelegate.controller != controller || oldDelegate.palette != palette;
}
