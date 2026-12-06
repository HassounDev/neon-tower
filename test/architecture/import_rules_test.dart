import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Enforces the dependency rules of docs/ARCHITECTURE.md §2 by reading the
/// import directives of every file under lib/.
void main() {
  test('rule engine catches known violations', () {
    expect(
      violations({
        'lib/core/a.dart': ['lib/features/x/domain/b.dart'],
        'lib/shared/a.dart': ['lib/infrastructure/b.dart'],
        'lib/infrastructure/a.dart': ['lib/shared/b.dart'],
        'lib/features/x/domain/a.dart': ['package:flutter/widgets.dart'],
        'lib/features/x/data/a.dart': ['lib/features/x/presentation/b.dart'],
        'lib/features/x/presentation/a.dart': ['lib/features/y/data/b.dart'],
        'lib/features/gameplay/domain/a.dart': [
          'lib/infrastructure/store/b.dart',
        ],
        'lib/features/gameplay/presentation/a.dart': [
          'package:cloud_firestore/cloud_firestore.dart',
        ],
        'lib/features/x/presentation/c.dart': [
          'package:google_mobile_ads/google_mobile_ads.dart',
        ],
        'lib/features/x/presentation/d.dart': [
          'lib/app/router/app_router.dart',
        ],
      }),
      // The gameplay-domain → store import breaks two rules.
      hasLength(11),
    );
  });

  test('rule engine accepts the allowed directions', () {
    expect(
      violations({
        'lib/app/app.dart': ['lib/features/x/presentation/a.dart'],
        'lib/core/l10n/l10n.dart': ['lib/l10n/app_localizations.dart'],
        'lib/infrastructure/ads/google_ads_gateway.dart': [
          'package:google_mobile_ads/google_mobile_ads.dart',
        ],
        'lib/shared/w.dart': ['lib/core/l10n/l10n.dart'],
        'lib/features/x/domain/a.dart': ['dart:math', 'lib/core/x.dart'],
        'lib/features/x/data/a.dart': [
          'lib/features/x/domain/b.dart',
          'lib/infrastructure/storage/s.dart',
        ],
        'lib/features/levels/domain/a.dart': [
          'lib/features/gameplay/domain/game_rules.dart',
        ],
        'lib/features/x/presentation/a.dart': [
          'lib/features/x/data/b.dart',
          'lib/features/y/presentation/y_providers.dart',
          'lib/app/router/app_routes.dart',
          'lib/shared/widgets/w.dart',
        ],
      }),
      isEmpty,
    );
  });

  test('lib/ respects the architecture rules', () {
    final imports = <String, List<String>>{};
    for (final file in Directory('lib').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      final path = file.path.replaceAll(r'\\', '/');
      if (path.startsWith('lib/l10n/')) continue; // generated
      imports[path] = _importsOf(path, file.readAsStringSync());
    }
    expect(imports, isNotEmpty);
    expect(violations(imports), isEmpty);
  });
}

final _directive = RegExp(
  r'''^\s*(?:import|export)\s+['"]([^'"]+)['"]''',
  multiLine: true,
);

/// Import targets of [path]: `dart:` / `package:` URIs as written, files of
/// this package as `lib/...` paths.
List<String> _importsOf(String path, String source) => [
  for (final m in _directive.allMatches(source))
    switch (m.group(1)!) {
      final uri when uri.startsWith('package:neon_tower/') =>
        'lib/${uri.substring('package:neon_tower/'.length)}',
      final uri when uri.startsWith('dart:') || uri.startsWith('package:') =>
        uri,
      final relative => _resolve(path, relative),
    },
];

/// [relative] resolved against the directory of [from] (POSIX paths).
String _resolve(String from, String relative) {
  final segments = from.split('/')..removeLast();
  for (final part in relative.split('/')) {
    if (part == '..') {
      segments.removeLast();
    } else if (part != '.') {
      segments.add(part);
    }
  }
  return segments.join('/');
}

/// Shared pure domains: the game engine (levels, Infinity, profile, rewards
/// build on its rules, events and results) and the wallet (rewards, shop,
/// purchases and inventory credit or debit through it).
const _sharedDomains = [
  'lib/features/gameplay/domain/',
  'lib/features/wallet/domain/',
];

bool _isSharedDomain(String path) => _sharedDomains.any(path.startsWith);

/// The ads SDK is confined to lib/infrastructure/ads (docs/ADS_PLAN.md §1);
/// other SDKs are banned in gameplay.
const _adsSdk = 'package:google_mobile_ads/';
const _adsInfrastructure = 'lib/infrastructure/ads/';
const _bannedInGameplay = [
  'package:firebase_',
  'package:cloud_',
  'package:in_app_purchase',
  'lib/infrastructure/firebase/',
  'lib/infrastructure/backend/',
  'lib/infrastructure/store/',
];

({String? feature, String? layer}) _featureOf(String path) {
  final parts = path.split('/');
  if (parts.length < 3 || parts[1] != 'features') {
    return (feature: null, layer: null);
  }
  return (feature: parts[2], layer: parts.length > 4 ? parts[3] : null);
}

/// Human-readable rule violations for an import graph.
List<String> violations(Map<String, List<String>> imports) {
  final found = <String>[];
  for (final MapEntry(key: from, value: targets) in imports.entries) {
    final (:feature, :layer) = _featureOf(from);
    for (final to in targets) {
      void fail(String rule) => found.add('$from → $to: $rule');
      final target = _featureOf(to);

      if (to.startsWith(_adsSdk) && !from.startsWith(_adsInfrastructure)) {
        fail('the ads SDK is used only in infrastructure/ads');
      }

      if (from.startsWith('lib/core/') &&
          (to.startsWith('lib/features/') ||
              to.startsWith('lib/infrastructure/') ||
              to.startsWith('lib/shared/') ||
              to.startsWith('lib/app/'))) {
        fail('core depends only on SDKs and l10n');
      }
      if (from.startsWith('lib/shared/') &&
          (to.startsWith('lib/features/') ||
              to.startsWith('lib/infrastructure/') ||
              to.startsWith('lib/app/'))) {
        fail('shared must not depend on features/infrastructure/app');
      }
      if (from.startsWith('lib/infrastructure/') &&
          (to.startsWith('lib/features/') ||
              to.startsWith('lib/shared/') ||
              to.startsWith('lib/app/'))) {
        fail('infrastructure must not depend on features/shared/app');
      }

      if (feature == null) continue;

      if (layer == 'domain' &&
          (to.startsWith('package:') ||
              to == 'dart:ui' ||
              (to.startsWith('lib/') &&
                  !to.startsWith('lib/core/') &&
                  !_isSharedDomain(to) &&
                  !to.startsWith('lib/features/$feature/domain/')))) {
        fail('domain is pure Dart');
      }
      if (layer == 'data' && target.layer == 'presentation') {
        fail('data must not depend on presentation');
      }
      if (target.feature != null &&
          target.feature != feature &&
          target.layer != 'presentation' &&
          !_isSharedDomain(to)) {
        fail("only another feature's providers (presentation) may be used");
      }
      if (to.startsWith('lib/app/') && to != 'lib/app/router/app_routes.dart') {
        fail('features may only use the route constants of app/');
      }
      if (feature == 'gameplay' && _bannedInGameplay.any(to.startsWith)) {
        fail('gameplay is independent of Firebase / backend / StoreKit');
      }
    }
  }
  return found;
}
