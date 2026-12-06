import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Game sound effects.
enum SoundEffect { tap, drop, perfect, gameOver }

/// Sound effects, independent of the audio package (chosen in Phase 3 after
/// latency measurements on a TestFlight build). Callers decide whether sound
/// is enabled (user setting).
abstract interface class SoundService {
  Future<void> play(SoundEffect effect);
}

/// Mock adapter until an audio package is added: plays nothing.
class NoopSoundService implements SoundService {
  const NoopSoundService();

  @override
  Future<void> play(SoundEffect effect) async {}
}

final soundServiceProvider = Provider<SoundService>(
  (ref) => const NoopSoundService(),
);
