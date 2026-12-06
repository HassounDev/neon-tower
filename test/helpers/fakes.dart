import 'package:neon_tower/infrastructure/audio/sound_service.dart';
import 'package:neon_tower/infrastructure/haptics/haptics_service.dart';

/// Records the haptics the app asks for (no platform channel).
class FakeHapticsService implements HapticsService {
  final played = <String>[];

  @override
  Future<void> selection() async => played.add('selection');

  @override
  Future<void> light() async => played.add('light');

  @override
  Future<void> medium() async => played.add('medium');

  @override
  Future<void> heavy() async => played.add('heavy');
}

/// Records the sound effects the app asks for.
class FakeSoundService implements SoundService {
  final played = <SoundEffect>[];
  var preloaded = false;

  @override
  Future<void> preload() async => preloaded = true;

  @override
  Future<void> play(SoundEffect effect) async => played.add(effect);
}
