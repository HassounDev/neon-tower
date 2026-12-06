import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../infrastructure/audio/sound_service.dart';
import '../../../infrastructure/haptics/haptics_service.dart';
import '../../settings/presentation/settings_controller.dart';
import '../domain/game_event.dart';

/// Turns game events into sound and haptics, following the user's settings.
class GameFeedback {
  GameFeedback({
    required this.haptics,
    required this.sound,
    required this.soundEnabled,
    required this.hapticsEnabled,
  });

  final HapticsService haptics;
  final SoundService sound;
  final bool soundEnabled;
  final bool hapticsEnabled;

  void handle(List<GameEvent> events) {
    for (final event in events) {
      final (effect, haptic) = switch (event) {
        RunStarted() => (SoundEffect.tap, haptics.selection),
        BlockPlaced(perfect: true, :final combo) => (
          SoundEffect.perfect(combo),
          haptics.medium,
        ),
        BlockPlaced() => (SoundEffect.drop, haptics.light),
        TowerRegrew() => (SoundEffect.regrow, null),
        RunFailed() => (SoundEffect.gameOver, haptics.heavy),
        TargetReached() => (SoundEffect.levelComplete, haptics.medium),
        RunRevived() => (SoundEffect.regrow, haptics.medium),
      };
      if (soundEnabled) sound.play(effect).ignore();
      if (hapticsEnabled && haptic != null) haptic().ignore();
    }
  }
}

final gameFeedbackProvider = Provider<GameFeedback>((ref) {
  final (sound, haptics) = ref.watch(
    settingsControllerProvider.select(
      (s) => (s.soundEnabled, s.hapticsEnabled),
    ),
  );
  return GameFeedback(
    haptics: ref.watch(hapticsServiceProvider),
    sound: ref.watch(soundServiceProvider),
    soundEnabled: sound,
    hapticsEnabled: haptics,
  );
});
