import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'core/environment/app_environment.dart';
import 'features/purchases/presentation/purchases_providers.dart';
import 'features/wallet/presentation/wallet_providers.dart';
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

  // App Store transactions are handled from the very start, so purchases
  // re-delivered by StoreKit (interrupted, Ask to Buy) are never missed.
  // Listened (not just read), like Muslim Prayer's privacy enforcer: the
  // coordinator must stay alive for the whole session.
  container.listen(purchaseCoordinatorProvider, (_, _) {});

  // Loads the sound effects in the background (first frame never waits).
  container.read(soundServiceProvider).preload().ignore();

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const NeonTowerApp(),
    ),
  );

  // Remote economy numbers: fetched after the first frame, never awaited;
  // offline or without Firebase the stored / default values stay active.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    container.read(economyConfigProvider.notifier).refresh().ignore();
    // Credits any purchase the server credited but this device missed.
    container.read(purchaseCoordinatorProvider).reconcile().ignore();
  });
}
