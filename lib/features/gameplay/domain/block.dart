/// A placed (or moving) block. Level 0 is the base platform.
class Block {
  const Block({required this.left, required this.width, required this.level});

  final double left;
  final double width;
  final int level;

  double get right => left + width;
  double get center => left + width / 2;

  Block movedTo(double left) => Block(left: left, width: width, level: level);

  @override
  bool operator ==(Object other) =>
      other is Block &&
      other.left == left &&
      other.width == width &&
      other.level == level;

  @override
  int get hashCode => Object.hash(left, width, level);

  @override
  String toString() => 'Block(level $level, $left..$right)';
}

/// A piece cut off by a misaligned drop (or a whole missed block), falling
/// out of the scene. Purely visual; it never affects the score.
class FallingPiece {
  FallingPiece({
    required this.left,
    required this.width,
    required this.bottom,
    required this.level,
    required this.velocityX,
    required this.spin,
  });

  double left;
  final double width;

  /// World y of the piece's bottom edge.
  double bottom;
  final int level;
  double velocityX;
  double velocityY = 0;

  /// Rotation (radians) and its speed.
  double angle = 0;
  final double spin;
}
