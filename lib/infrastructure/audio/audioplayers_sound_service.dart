import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import 'sound_service.dart';

/// [SoundService] on the `audioplayers` package: one small player pool per
/// effect (overlapping plays, no reload), loaded once.
///
/// iOS audio session: *ambient* — respects the silent switch and mixes with
/// the player's own music, as expected from a casual game.
///
/// Never throws: if audio cannot start (no device output, platform error),
/// the game simply stays silent.
class AudioplayersSoundService implements SoundService {
  AudioplayersSoundService();

  final _pools = <SoundEffect, AudioPool>{};
  Future<void>? _loading;
  bool _failed = false;

  @override
  Future<void> preload() => _loading ??= _load();

  Future<void> _load() async {
    try {
      await AudioPlayer.global.setAudioContext(
        AudioContext(
          iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
        ),
      );
      for (final effect in SoundEffect.values) {
        _pools[effect] = await AudioPool.createFromAsset(
          path: effect.assetPath,
          maxPlayers: 3,
        );
      }
    } on Object catch (e) {
      _failed = true;
      if (kDebugMode) debugPrint('Sound unavailable: $e');
    }
  }

  @override
  Future<void> play(SoundEffect effect) async {
    await preload();
    if (_failed) return;
    try {
      await _pools[effect]?.start();
    } on Object catch (e) {
      if (kDebugMode) debugPrint('Sound ${effect.name} failed: $e');
    }
  }
}
