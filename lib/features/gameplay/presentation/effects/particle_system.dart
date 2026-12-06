import 'dart:math';

/// One spark. World units, like the simulation.
class Particle {
  Particle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.life,
    required this.size,
    required this.colorIndex,
  }) : maxLife = life;

  double x;
  double y;
  double vx;
  double vy;
  double life;
  final double maxLife;
  final double size;

  /// Index into the painter's palette.
  final int colorIndex;

  /// 1 when born, 0 when gone.
  double get strength => (life / maxLife).clamp(0, 1);
}

/// Pooled, capped spark bursts (Perfect Stack, landing dust). Pure Dart and
/// seeded, so it is testable and never allocates without bound.
class ParticleSystem {
  ParticleSystem({required Random random, this.capacity = 260})
    : _random = random;

  final Random _random;
  final int capacity;
  final _particles = <Particle>[];

  static const gravity = -60.0;

  List<Particle> get particles => _particles;

  /// Emits [count] sparks from ([x], [y]) spread along [spread] units.
  void burst({
    required double x,
    required double y,
    required int count,
    required int colorIndex,
    double spread = 0,
    double speed = 40,
  }) {
    for (var i = 0; i < count; i++) {
      if (_particles.length >= capacity) _particles.removeAt(0);
      final angle = _random.nextDouble() * pi; // upwards half-circle
      final velocity = speed * (0.4 + _random.nextDouble() * 0.8);
      _particles.add(
        Particle(
          x: x + (_random.nextDouble() - 0.5) * spread,
          y: y,
          vx: cos(angle) * velocity,
          vy: sin(angle) * velocity,
          life: 0.45 + _random.nextDouble() * 0.5,
          size: 0.5 + _random.nextDouble() * 0.9,
          colorIndex: colorIndex,
        ),
      );
    }
  }

  void step(double dt) {
    for (final p in _particles) {
      p.vy += gravity * dt;
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.life -= dt;
    }
    _particles.removeWhere((p) => p.life <= 0);
  }
}
