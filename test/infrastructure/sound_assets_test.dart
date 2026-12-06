import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:neon_tower/infrastructure/audio/sound_service.dart';

/// Every effect has a bundled, valid, short WAV file (tool/generate_sounds.py).
void main() {
  test('assets/sounds is bundled', () {
    expect(
      File('pubspec.yaml').readAsStringSync(),
      contains('- assets/sounds/'),
    );
  });

  for (final effect in SoundEffect.values) {
    test('${effect.name}: 44.1 kHz mono 16-bit WAV under 1.1 s', () {
      final file = File('assets/${effect.assetPath}');
      expect(file.existsSync(), isTrue, reason: file.path);
      final bytes = file.readAsBytesSync();
      final header = ByteData.sublistView(bytes, 0, 44);
      expect(String.fromCharCodes(bytes.sublist(0, 4)), 'RIFF');
      expect(String.fromCharCodes(bytes.sublist(8, 12)), 'WAVE');
      expect(header.getUint16(22, Endian.little), 1, reason: 'mono');
      expect(header.getUint32(24, Endian.little), 44100);
      expect(header.getUint16(34, Endian.little), 16);
      final seconds = (bytes.length - 44) / (44100 * 2);
      expect(seconds, lessThan(1.1));
    });
  }
}
