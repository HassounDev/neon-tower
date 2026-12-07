import 'dart:collection';
import 'dart:math';

import 'block.dart';
import 'game_event.dart';
import 'game_rules.dart';
import 'run_result.dart';

enum GamePhase {
  /// Waiting for the first tap.
  ready,
  playing,

  /// The block missed the tower.
  failed,

  /// The level target was reached.
  completed;

  bool get isOver => this == failed || this == completed;
}

/// The stacking game, as pure deterministic Dart: no Flutter, no clock, no
/// global randomness. Time only advances through [step]; randomness only
/// comes from the seeded generator. Same rules + seed + taps at the same
/// steps ⇒ the same run (replays, tests).
class StackSimulation {
  StackSimulation({required this.rules, required int seed})
    : _random = Random(seed) {
    _stack.add(
      Block(left: -rules.startWidth / 2, width: rules.startWidth, level: 0),
    );
  }

  final GameRules rules;
  final Random _random;

  /// Downward acceleration of falling pieces (units / s²).
  static const gravity = 420.0;

  /// The camera keeps the top of the tower this many blocks above the bottom
  /// of the view.
  static const cameraLeadBlocks = 6;

  /// Second Chance widens the top platform and the next moving block by this
  /// factor (docs/GAMEPLAY.md §Second Chance)…
  static const reviveWidthFactor = 5.0;

  /// …capped to this share of the playfield, so both stay inside it and the
  /// moving block still travels.
  static const reviveMaxWidthShare = 0.9;

  final _stack = <Block>[];
  final _falling = <FallingPiece>[];
  final _events = <GameEvent>[];

  Block? _moving;
  double _direction = 1;
  double _speed = 0;
  double _cameraY = 0;
  double _elapsed = 0;

  GamePhase _phase = GamePhase.ready;
  int _revives = 0;
  int _score = 0;
  int _combo = 0;
  int _maxCombo = 0;
  int _perfects = 0;

  // --- Read-only state --------------------------------------------------------

  GamePhase get phase => _phase;

  /// Index 0 is the base platform.
  /// Read-only view (no copy: the painter reads it every frame).
  List<Block> get stack => UnmodifiableListView(_stack);
  Block get top => _stack.last;
  Block? get moving => _moving;
  List<FallingPiece> get falling => UnmodifiableListView(_falling);

  /// Blocks placed on the base.
  int get height => _stack.length - 1;
  int get score => _score;
  int get combo => _combo;
  int get maxCombo => _maxCombo;
  int get perfects => _perfects;
  double get speed => _speed;

  /// Second Chance was used in this run (at least once).
  bool get revived => _revives > 0;

  /// Second Chances used in this run.
  int get revives => _revives;

  /// Second Chances still available ([GameRules.maxRevives] per run).
  int get revivesLeft =>
      _phase == GamePhase.completed ? 0 : max(0, rules.maxRevives - _revives);

  /// Second Chance is possible: the run just failed and the per-run limit
  /// is not reached.
  bool get canRevive => _phase == GamePhase.failed && revivesLeft > 0;

  /// World y at the bottom of the view (smoothed).
  double get cameraY => _cameraY;
  double get elapsed => _elapsed;

  /// World y of the bottom edge of the block at [level] (base: -blockHeight).
  double bottomOf(int level) => (level - 1) * rules.blockHeight;

  RunResult get result => RunResult(
    height: height,
    score: _score,
    perfects: _perfects,
    maxCombo: _maxCombo,
    completed: _phase == GamePhase.completed,
    duration: Duration(microseconds: (_elapsed * 1e6).round()),
    revived: revived,
    revives: _revives,
    revivesLeft: revivesLeft,
  );

  /// Events since the last call.
  List<GameEvent> drainEvents() {
    final events = List<GameEvent>.of(_events);
    _events.clear();
    return events;
  }

  // --- Input ---------------------------------------------------------------------

  /// The player's single action: starts the run, then drops the block.
  void tap() {
    switch (_phase) {
      case GamePhase.ready:
        _phase = GamePhase.playing;
        _events.add(const RunStarted());
        _spawn();
      case GamePhase.playing:
        _drop();
      case GamePhase.failed || GamePhase.completed:
        break;
    }
  }

  /// Second Chance: after a miss, play continues on the same tower with a
  /// fresh block (the missed one has fallen away). Ignored unless
  /// [canRevive]. The combo restarts; the score is kept.
  ///
  /// Up to [GameRules.maxRevives] per run. Each time, the top platform
  /// becomes [reviveWidthFactor] times wider (capped to
  /// [reviveMaxWidthShare] of the playfield), grown around its own centre
  /// and kept inside the playfield; the next moving block takes the same
  /// width. Later blocks inherit it as usual (trims can still shrink them),
  /// and for the rest of this run every moving block stays inside the
  /// playfield. Nothing changes for the next run (a new simulation).
  void revive() {
    if (!canRevive) return;
    _revives++;
    _phase = GamePhase.playing;
    _combo = 0;
    _widenTop();
    _events.add(RunRevived(width: top.width, count: _revives));
    _spawn();
  }

  void _widenTop() {
    final old = top;
    final width = min(
      old.width * reviveWidthFactor,
      rules.worldWidth * reviveMaxWidthShare,
    );
    final half = rules.worldWidth / 2;
    final left = (old.center - width / 2).clamp(-half, half - width);
    _stack[_stack.length - 1] = Block(
      left: left,
      width: width,
      level: old.level,
    );
  }

  /// How far the moving block's centre may travel. Normal play keeps the
  /// rules' travel; after Second Chance the (wider) block never leaves the
  /// playfield.
  double _travelFor(double width) => revived
      ? min(rules.travel, max(0.0, rules.worldWidth / 2 - width / 2))
      : rules.travel;

  // --- Time ------------------------------------------------------------------------

  /// Advances the world by [dt] seconds.
  void step(double dt) {
    if (dt <= 0) return;
    if (_phase == GamePhase.playing) {
      _elapsed += dt;
      _moveBlock(dt);
    }
    _updateFalling(dt);
    _updateCamera(dt);
  }

  void _moveBlock(double dt) {
    final moving = _moving;
    if (moving == null) return;
    final travel = _travelFor(moving.width);
    var center = moving.center + _direction * _speed * dt;
    // Bounce at the travel limits (reflect the overshoot, clamped for very
    // short travels).
    if (center > travel) {
      center = (2 * travel - center).clamp(-travel, travel);
      _direction = -1;
    } else if (center < -travel) {
      center = (-2 * travel - center).clamp(-travel, travel);
      _direction = 1;
    }
    _moving = moving.movedTo(center - moving.width / 2);
  }

  void _updateFalling(double dt) {
    for (final piece in _falling) {
      piece.velocityY -= gravity * dt;
      piece.bottom += piece.velocityY * dt;
      piece.left += piece.velocityX * dt;
      piece.angle += piece.spin * dt;
    }
    // Gone once well below the view.
    _falling.removeWhere((p) => p.bottom < _cameraY - 40 * rules.blockHeight);
  }

  void _updateCamera(double dt) {
    final target = max(
      0.0,
      bottomOf(_stack.length) - cameraLeadBlocks * rules.blockHeight,
    );
    // Critically damped approach, frame-rate independent.
    _cameraY += (target - _cameraY) * (1 - exp(-6 * dt));
  }

  // --- Rules -------------------------------------------------------------------------

  void _spawn() {
    final level = _stack.length;
    final width = top.width;
    final travel = _travelFor(width);
    // Alternate the entry side; a small seeded jitter avoids identical runs.
    _direction = level.isOdd ? 1 : -1;
    final jitter = _random.nextDouble() * travel * 0.15;
    final center = -_direction * (travel - jitter);
    _speed = rules.speedAt(height);
    _moving = Block(left: center - width / 2, width: width, level: level);
  }

  void _drop() {
    final moving = _moving;
    if (moving == null) return;
    final below = top;
    final offset = moving.left - below.left;

    if (offset.abs() <= rules.perfectTolerance) {
      _placePerfect(moving, below);
    } else {
      final left = max(moving.left, below.left);
      final right = min(moving.right, below.right);
      if (right - left <= 0) {
        _miss(moving);
        return;
      }
      _placeTrimmed(moving, below, left, right);
    }

    final target = rules.targetHeight;
    if (target != null && height >= target) {
      _moving = null;
      _phase = GamePhase.completed;
      _events.add(const TargetReached());
    } else {
      _spawn();
    }
  }

  void _placePerfect(Block moving, Block below) {
    _combo++;
    _perfects++;
    _maxCombo = max(_maxCombo, _combo);
    var placed = Block(
      left: below.left,
      width: below.width,
      level: moving.level,
    );
    var regrew = false;
    if (_combo % rules.comboForGrowth == 0 && placed.width < rules.startWidth) {
      final width = min(rules.startWidth, placed.width + rules.growthAmount);
      placed = Block(
        left: placed.center - width / 2,
        width: width,
        level: placed.level,
      );
      regrew = true;
    }
    _stack.add(placed);
    final points = 1 + min<int>(_combo, rules.perfectBonusCap);
    _score += points;
    _events.add(
      BlockPlaced(
        level: placed.level,
        perfect: true,
        combo: _combo,
        points: points,
        placedWidth: placed.width,
        cutWidth: 0,
        center: placed.center,
      ),
    );
    if (regrew) _events.add(TowerRegrew(width: placed.width));
  }

  void _placeTrimmed(Block moving, Block below, double left, double right) {
    _combo = 0;
    final placed = Block(left: left, width: right - left, level: moving.level);
    _stack.add(placed);
    // The overhanging part falls away on its side.
    final cutLeft = moving.left < below.left ? moving.left : below.right;
    final cutRight = moving.left < below.left ? below.left : moving.right;
    final side = moving.left < below.left ? -1.0 : 1.0;
    _addFalling(cutLeft, cutRight - cutLeft, moving.level, side);
    _score += 1;
    _events.add(
      BlockPlaced(
        level: placed.level,
        perfect: false,
        combo: 0,
        points: 1,
        placedWidth: placed.width,
        cutWidth: cutRight - cutLeft,
        center: placed.center,
      ),
    );
  }

  void _miss(Block moving) {
    _combo = 0;
    _moving = null;
    final side = moving.center < top.center ? -1.0 : 1.0;
    _addFalling(moving.left, moving.width, moving.level, side);
    _phase = GamePhase.failed;
    _events.add(const RunFailed());
  }

  void _addFalling(double left, double width, int level, double side) {
    _falling.add(
      FallingPiece(
        left: left,
        width: width,
        bottom: bottomOf(level),
        level: level,
        velocityX: side * (10 + _random.nextDouble() * 10),
        spin: side * (1 + _random.nextDouble() * 2),
      ),
    );
  }
}
