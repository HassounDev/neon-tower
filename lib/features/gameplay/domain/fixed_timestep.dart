/// Converts variable frame times into a whole number of fixed simulation
/// steps, so physics is identical at 60 Hz, 120 Hz (ProMotion) and in tests.
class FixedTimestep {
  FixedTimestep({this.step = 1 / 120, this.maxStepsPerFrame = 8})
    : assert(step > 0),
      assert(maxStepsPerFrame > 0);

  /// Simulation step in seconds.
  final double step;

  /// After a long stall (debugger, background) the simulation does not try
  /// to catch up more than this many steps in one frame.
  final int maxStepsPerFrame;

  double _accumulator = 0;

  /// Adds [frameSeconds] of real time; returns how many steps to run now.
  int advance(double frameSeconds) {
    if (frameSeconds <= 0) return 0;
    _accumulator += frameSeconds;
    var steps = (_accumulator / step).floor();
    _accumulator -= steps * step;
    if (steps > maxStepsPerFrame) {
      steps = maxStepsPerFrame;
      _accumulator = 0;
    }
    return steps;
  }

  void reset() => _accumulator = 0;
}
