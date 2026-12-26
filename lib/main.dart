import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'core/environment/app_environment.dart';
import 'features/account/presentation/account_providers.dart';
import 'features/account/presentation/cloud_sync.dart';
import 'features/ads/presentation/ads_providers.dart';
import 'features/purchases/presentation/purchases_providers.dart';
import 'features/wallet/presentation/wallet_providers.dart';
import 'infrastructure/audio/sound_service.dart';
import 'infrastructure/auth/auth_service.dart';
import 'infrastructure/firebase/firebase_initializer.dart';
import 'infrastructure/storage/shared_preferences_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Loaded before the first frame so saved settings apply immediately.
  final preferences = await SharedPreferences.getInstance();

  // One container for the app, also readable outside the widget tree.
  // Firebase is optional (docs/FIREBASE_ARCHITECTURE.md) and starts in the
  // background: the first screen never waits for it, and without it (no
  // configuration, offline first launch) the game works fully; only store
  // purchases are unavailable.
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(preferences),
      appEnvironmentProvider.overrideWithValue(AppEnvironment.current),
      firebaseInitializerProvider.overrideWithValue(
        FirebaseInitializer(initializeApp: Firebase.initializeApp),
      ),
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

  AppLifecycleListener(
    // Leaving the game: what was just earned goes to the server now.
    onPause: () => unawaited(container.read(cloudSyncProvider).sync()),
    onResume: () {
      // Interstitials never appear right after a return from the background.
      container.read(adsControllerProvider.notifier).notifyResumed();
      unawaited(
        container.read(accountControllerProvider.notifier).resumeMerge(),
      );
    },
  );

  WidgetsBinding.instance.addPostFrameCallback(
    (_) => unawaited(_startOnline(container)),
  );
}

/// After the first frame, never awaited by the UI: Firebase → anonymous
/// sign-in → remote values (economy, promotions, purchase switch, ads) →
/// unfinished account merge → reconciliation of server-credited purchases →
/// wallet and progress sync, then ads (UMP consent → SDK → preload;
/// docs/ADS_PLAN.md). Each step degrades to the local behaviour
/// when it cannot run; ads start even when Firebase is unavailable.
Future<void> _startOnline(ProviderContainer container) async {
  container.read(cloudSyncProvider).start();
  try {
    final status = await container.read(firebaseStatusProvider.future);
    if (kDebugMode && !status.available) {
      debugPrint('Firebase unavailable (${status.reason}); running without.');
    }
    await container.read(authUidProvider.future);
    await container.read(economyConfigProvider.notifier).refresh();
    await container.read(accountControllerProvider.notifier).resumeMerge();
    await container.read(purchaseCoordinatorProvider).reconcile();
    await container.read(cloudSyncProvider).sync();
  } on Object catch (e) {
    if (kDebugMode) debugPrint('Online start-up step failed: $e');
  }
  try {
    await container.read(adsControllerProvider.notifier).start();
  } on Object catch (e) {
    if (kDebugMode) debugPrint('Ads start-up failed: $e');
  }
}
