import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'core/environment/app_environment.dart';
import 'infrastructure/audio/sound_service.dart';
import 'infrastructure/storage/shared_preferences_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Loaded before the first frame so saved settings apply immediately.
  final preferences = await SharedPreferences.getInstance();

  // One container for the app, also readable outside the widget tree (later:
  // Firebase start-up in the background, the StoreKit purchase listener,
  // error handlers — docs/ARCHITECTURE.md §6). Firebase is not configured in
  // Backend services (analytics, remote config) are mock adapters until
  // Firebase arrives (Phases 3–5).
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(preferences),
      appEnvironmentProvider.overrideWithValue(AppEnvironment.current),
    ],
  );

  // Loads the sound effects in the background (first frame never waits).
  container.read(soundServiceProvider).preload().ignore();

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const NeonTowerApp(),
    ),
  );
}
