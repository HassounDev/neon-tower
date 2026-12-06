import 'package:flutter_test/flutter_test.dart';
import 'package:neon_tower/features/gameplay/domain/game_event.dart';
import 'package:neon_tower/features/gameplay/presentation/game_feedback.dart';
import 'package:neon_tower/features/settings/data/shared_prefs_settings_repository.dart';
import 'package:neon_tower/infrastructure/audio/sound_service.dart';

import '../../../helpers/fakes.dart';
import '../../../helpers/test_app.dart';

BlockPlaced placed({bool perfect = false, int combo = 0}) => BlockPlaced(
  level: 1,
  perfect: perfect,
  combo: combo,
  points: 1,
  placedWidth: 10,
  cutWidth: 0,
  center: 0,
);

void main() {
  final events = <GameEvent>[
    const RunStarted(),
    placed(),
    placed(perfect: true, combo: 1),
    placed(perfect: true, combo: 4),
    const TowerRegrew(width: 50),
    const RunFailed(),
    const TargetReached(),
  ];

  test('maps every event to its sound and haptic', () {
    final haptics = FakeHapticsService();
    final sound = FakeSoundService();
    GameFeedback(
      haptics: haptics,
      sound: sound,
      soundEnabled: true,
      hapticsEnabled: true,
    ).handle(events);
    expect(sound.played, [
      SoundEffect.tap,
      SoundEffect.drop,
      SoundEffect.perfect1,
      SoundEffect.perfect4,
      SoundEffect.regrow,
      SoundEffect.gameOver,
      SoundEffect.levelComplete,
    ]);
    expect(haptics.played, [
      'selection',
      'light',
      'medium',
      'medium',
      'heavy',
      'medium',
    ]);
  });

  test('respects the sound and haptics settings', () async {
    final haptics = FakeHapticsService();
    final sound = FakeSoundService();
    final container = testContainer(
      await testPreferences({
        SharedPrefsSettingsRepository.kSound: false,
        SharedPrefsSettingsRepository.kHaptics: false,
      }),
    );
    addTearDown(container.dispose);
    GameFeedback(
      haptics: haptics,
      sound: sound,
      soundEnabled: false,
      hapticsEnabled: false,
    ).handle(events);
    expect(sound.played, isEmpty);
    expect(haptics.played, isEmpty);

    final fromProvider = container.read(gameFeedbackProvider);
    expect(fromProvider.soundEnabled, isFalse);
    expect(fromProvider.hapticsEnabled, isFalse);
  });

  test('perfect chime rises with the combo and tops out', () {
    expect(SoundEffect.perfect(0), SoundEffect.perfect1);
    expect(SoundEffect.perfect(3), SoundEffect.perfect3);
    expect(SoundEffect.perfect(9), SoundEffect.perfect5);
  });
}
