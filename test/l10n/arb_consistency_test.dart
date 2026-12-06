import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:neon_tower/features/settings/domain/game_settings.dart';

/// Every translation defines exactly the keys of the English template, with
/// non-empty values, so no screen silently falls back to English.
void main() {
  Map<String, Object?> readArb(String code) =>
      jsonDecode(File('lib/l10n/app_$code.arb').readAsStringSync())
          as Map<String, Object?>;

  Set<String> messageKeys(Map<String, Object?> arb) =>
      arb.keys.where((k) => !k.startsWith('@')).toSet();

  final templateKeys = messageKeys(readArb('en'));

  test('every template key documents itself for translators', () {
    final arb = readArb('en');
    for (final key in templateKeys) {
      expect(arb['@$key'], isA<Map<String, Object?>>(), reason: key);
    }
  });

  for (final language in AppLanguage.values.where((l) => l != AppLanguage.en)) {
    final code = language.code;
    test('app_$code.arb matches app_en.arb', () {
      final arb = readArb(code);
      expect(arb['@@locale'], code);
      expect(messageKeys(arb), templateKeys);
      for (final key in templateKeys) {
        expect(
          arb[key],
          isA<String>().having((s) => s.trim(), 'value', isNotEmpty),
          reason: '$code: $key',
        );
      }
    });
  }
}
