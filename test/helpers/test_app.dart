import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:neon_tower/app/app.dart';
import 'package:neon_tower/core/environment/app_environment.dart';
import 'package:neon_tower/core/time/clock.dart';
import 'package:neon_tower/infrastructure/audio/sound_service.dart';
import 'package:neon_tower/infrastructure/database/app_database.dart';
import 'package:neon_tower/infrastructure/haptics/haptics_service.dart';
import 'package:neon_tower/infrastructure/storage/shared_preferences_provider.dart';
import 'package:neon_tower/infrastructure/store/store_gateway.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

/// Default "now" for tests.
final testNow = DateTime.utc(2026, 12, 6, 12);

/// In-memory [SharedPreferences] seeded with [values].
Future<SharedPreferences> testPreferences([
  Map<String, Object> values = const {},
]) {
  SharedPreferences.setMockInitialValues(values);
  return SharedPreferences.getInstance();
}

/// Overrides used by every test: in-memory prefs, development environment,
/// fixed clock, fake haptics and sound (no platform channels).
List<Override> testOverrides(
  SharedPreferences preferences, {
  FakeHapticsService? haptics,
  FakeSoundService? sound,
  DateTime Function()? clock,
  StoreGateway? store,
}) => [
  sharedPreferencesProvider.overrideWithValue(preferences),
  appEnvironmentProvider.overrideWithValue(AppEnvironment.development),
  clockProvider.overrideWithValue(clock ?? () => testNow),
  hapticsServiceProvider.overrideWithValue(haptics ?? FakeHapticsService()),
  soundServiceProvider.overrideWithValue(sound ?? FakeSoundService()),
  // No StoreKit in tests.
  storeGatewayProvider.overrideWithValue(store ?? FakeStoreGateway()),
  // In-memory database (one per test app), closed with the container.
  appDatabaseProvider.overrideWith((ref) {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final db = AppDatabase.memory();
    ref.onDispose(db.close);
    return db;
  }),
];

/// A container for non-widget tests, disposed with the test.
ProviderContainer testContainer(
  SharedPreferences preferences, {
  List<Override> extra = const [],
  DateTime Function()? clock,
}) => ProviderContainer(
  overrides: [
    ...testOverrides(preferences, clock: clock),
    ...extra,
  ],
);

/// The full app wired like `main()`.
Widget testApp(
  SharedPreferences preferences, {
  FakeHapticsService? haptics,
  FakeSoundService? sound,
  DateTime Function()? clock,
  StoreGateway? store,
  List<Override> extra = const [],
}) => ProviderScope(
  overrides: [
    ...testOverrides(
      preferences,
      haptics: haptics,
      sound: sound,
      clock: clock,
      store: store,
    ),
    ...extra,
  ],
  child: const NeonTowerApp(),
);
