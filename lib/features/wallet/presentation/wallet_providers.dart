import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/time/clock.dart';
import '../../../infrastructure/database/app_database.dart';
import '../../../infrastructure/remote_config/remote_config_service.dart';
import '../../../infrastructure/storage/shared_preferences_provider.dart';
import '../data/drift_ledger_repository.dart';
import '../data/economy_config_repository.dart';
import '../domain/economy_config.dart';
import '../domain/wallet.dart';
import '../domain/wallet_service.dart';

// --- Dependencies ----------------------------------------------------------

final ledgerRepositoryProvider = Provider<LedgerRepository>(
  (ref) => DriftLedgerRepository(ref.watch(appDatabaseProvider)),
);

/// Random ids for non-idempotent lines (exchanges, spends, runs).
final idGeneratorProvider = Provider<String Function()>((ref) {
  final random = Random.secure();
  return () => [
    for (var i = 0; i < 16; i++)
      random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ].join();
});

final economyConfigRepositoryProvider = Provider<EconomyConfigRepository>(
  (ref) => EconomyConfigRepository(
    ref.watch(sharedPreferencesProvider),
    ref.watch(remoteConfigServiceProvider),
  ),
);

/// Active economy numbers (defaults → last valid → remote).
final economyConfigProvider =
    NotifierProvider<EconomyConfigController, EconomyConfig>(
      EconomyConfigController.new,
    );

class EconomyConfigController extends Notifier<EconomyConfig> {
  @override
  EconomyConfig build() => ref.read(economyConfigRepositoryProvider).initial();

  /// Background refresh (also activates every other Remote Config value);
  /// never throws.
  Future<void> refresh() async {
    final next = await ref.read(economyConfigRepositoryProvider).refresh(state);
    if (!ref.mounted) return;
    state = next;
    ref.read(remoteConfigRevisionProvider.notifier).bump();
  }
}

final walletServiceProvider = Provider<WalletService>(
  (ref) => WalletService(
    ledger: ref.watch(ledgerRepositoryProvider),
    config: ref.watch(economyConfigProvider),
    now: ref.watch(clockProvider),
    newId: ref.watch(idGeneratorProvider),
  ),
);

// --- State -----------------------------------------------------------------

final balanceProvider = StreamProvider<Balance>(
  (ref) => ref.watch(ledgerRepositoryProvider).watchBalance(),
);

final walletHistoryProvider = StreamProvider<List<LedgerEntry>>(
  (ref) => ref.watch(ledgerRepositoryProvider).watchHistory(),
);

final ownedItemsProvider = StreamProvider<Set<String>>(
  (ref) => ref.watch(ledgerRepositoryProvider).watchOwnedItems(),
);
