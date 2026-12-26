import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:neon_tower/features/inventory/domain/skins.dart';
import 'package:neon_tower/features/levels/data/bundled_level_catalog.dart';
import 'package:neon_tower/features/wallet/domain/economy_config.dart';
import 'package:neon_tower/features/wallet/domain/wallet.dart';

/// The server only accepts what the app really pays or charges
/// (functions/src/economy.json).
void main() {
  final server =
      jsonDecode(File('functions/src/economy.json').readAsStringSync())
          as Map<String, Object?>;

  test('the newest server economy is the app default', () {
    final economy = (server['economies']! as List).first as Map;
    final app = EconomyConfig.defaults.toJson();
    for (final MapEntry(:key, :value) in economy.entries) {
      expect(value, app[key], reason: '$key');
    }
    // Per-block pay is only bounded by the caps; the rest must be listed.
    expect(app.keys.toSet().difference(economy.keys.toSet()), {
      'coinsPerBlock',
      'coinsPerPerfect',
    });
  });

  test('same levels', () {
    final perWorld = server['levelsPerWorld']! as List;
    expect([
      for (var w = 1; w <= perWorld.length; w++)
        for (var l = 1; l <= (perWorld[w - 1] as int); l++)
          'w$w-l${'$l'.padLeft(2, '0')}',
    ], BundledLevelCatalog.build().levels.map((l) => l.id));
  });

  test('same skin prices', () {
    expect(server['skins'], {
      for (final skin in Skins.all)
        if (skin.price case final price?)
          skin.id: {
            'coins': price.currency == Currency.coins ? price.amount : 0,
            'gems': price.currency == Currency.gems ? price.amount : 0,
          },
    });
  });

  test('same number of Second Chances per run', () {
    for (final level in BundledLevelCatalog.build().levels) {
      expect(level.toRules().maxRevives, server['secondChancesPerRun']);
    }
  });
}
