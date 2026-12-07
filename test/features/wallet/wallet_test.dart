import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:neon_tower/features/wallet/data/drift_ledger_repository.dart';
import 'package:neon_tower/features/wallet/domain/economy_config.dart';
import 'package:neon_tower/features/wallet/domain/wallet.dart';
import 'package:neon_tower/features/wallet/domain/wallet_service.dart';
import 'package:neon_tower/infrastructure/database/app_database.dart';

void main() {
  late AppDatabase db;
  late DriftLedgerRepository ledger;
  late WalletService wallet;
  var ids = 0;
  final now = DateTime.utc(2026, 12, 6, 12);

  setUp(() {
    db = AppDatabase.memory();
    ledger = DriftLedgerRepository(db);
    wallet = WalletService(
      ledger: ledger,
      config: EconomyConfig.defaults,
      now: () => now,
      newId: () => 'id${ids++}',
    );
  });
  tearDown(() => db.close());

  Future<void> give({int coins = 0, int gems = 0, String id = 'seed'}) =>
      wallet.grant(
        id: id,
        kind: LedgerKind.adjustment,
        reward: Reward(coins: coins, gems: gems),
        sourceRef: 'test',
      );

  group('ledger', () {
    test('balance is the sum of the history', () async {
      expect(await ledger.balance(), Balance.zero);
      await give(coins: 500, gems: 20);
      await give(coins: 100, id: 'second');
      expect(await ledger.balance(), const Balance(coins: 600, gems: 20));
      final history = await ledger.watchHistory().first;
      expect(history.map((e) => e.id), containsAll(['seed', 'second']));
    });

    test('a one-time credit can never be paid twice', () async {
      expect(
        await give(coins: 50).then((_) => ledger.balance()),
        const Balance(coins: 50, gems: 0),
      );
      final again = await wallet.grant(
        id: 'seed',
        kind: LedgerKind.reward,
        reward: const Reward(coins: 50),
        sourceRef: 'retry',
      );
      expect(again, isFalse);
      expect((await ledger.balance()).coins, 50);
    });

    test('credits cannot be negative; empty rewards write nothing', () async {
      expect(
        () => ledger.credit(
          LedgerEntry(
            id: 'x',
            kind: LedgerKind.reward,
            coinsDelta: -1,
            sourceRef: '',
            createdAt: now,
          ),
        ),
        throwsArgumentError,
      );
      expect(
        await wallet.grant(
          id: 'empty',
          kind: LedgerKind.reward,
          reward: Reward.none,
          sourceRef: '',
        ),
        isFalse,
      );
    });

    test('balance stream follows changes', () async {
      final values = <Balance>[];
      final sub = ledger.watchBalance().listen(values.add);
      await pumpEventQueue();
      await give(coins: 10);
      await pumpEventQueue();
      await sub.cancel();
      expect(values.first, Balance.zero);
      expect(values.last, const Balance(coins: 10, gems: 0));
    });
  });

  group('spending', () {
    test('never goes below zero', () async {
      await give(coins: 299);
      await expectLater(
        wallet.pay(const Price.coins(300), 'second-chance'),
        throwsA(isA<InsufficientFunds>()),
      );
      expect((await ledger.balance()).coins, 299);
      await give(coins: 1, id: 'top-up');
      await wallet.pay(const Price.coins(300), 'second-chance');
      expect((await ledger.balance()).coins, 0);
    });

    test('concurrent spends cannot overdraw', () async {
      await give(coins: 300);
      final results = await Future.wait([
        wallet
            .pay(const Price.coins(300), 'a')
            .then((_) => true, onError: (Object _) => false),
        wallet
            .pay(const Price.coins(300), 'b')
            .then((_) => true, onError: (Object _) => false),
      ]);
      expect(results.where((ok) => ok), hasLength(1));
      expect((await ledger.balance()).coins, 0);
    });

    test('items are bought once and owned', () async {
      await give(gems: 200);
      await wallet.buyItem('skin.prism', const Price.gems(60));
      expect(await ledger.ownedItems(), {'skin.prism'});
      await expectLater(
        wallet.buyItem('skin.prism', const Price.gems(60)),
        throwsA(isA<AlreadyOwned>()),
      );
      expect((await ledger.balance()).gems, 140);
    });

    test('credits can grant items (bundles)', () async {
      await wallet.grant(
        id: 'purchase:tx1',
        kind: LedgerKind.purchase,
        reward: const Reward(coins: 10000, gems: 60),
        sourceRef: 'bundle.starter',
        items: ['skin.sunset'],
      );
      expect(await ledger.ownedItems(), {'skin.sunset'});
    });
  });

  group('exchange', () {
    test('10 Gems = 1,000 Coins by default, in steps of 10', () async {
      await give(gems: 25);
      expect(await wallet.exchange(20), 2000);
      expect(await ledger.balance(), const Balance(coins: 2000, gems: 5));
      await expectLater(wallet.exchange(5), throwsA(isA<InvalidExchange>()));
      await expectLater(wallet.exchange(10), throwsA(isA<InsufficientFunds>()));
      await expectLater(wallet.exchange(0), throwsA(isA<InvalidExchange>()));
    });

    test('Second Chance prices are equivalent at the default rate', () {
      const c = EconomyConfig.defaults;
      expect(c.secondChanceGems * c.coinsPerGem, c.secondChanceCoins);
    });

    test('Second Chance prices progress 300 → 600 → 1,200 and 3 → 6 → 12', () {
      const c = EconomyConfig.defaults;
      expect(
        [for (var i = 0; i < 3; i++) c.secondChanceCoinPriceAt(i).amount],
        [300, 600, 1200],
      );
      expect(
        [for (var i = 0; i < 3; i++) c.secondChanceGemPriceAt(i).amount],
        [3, 6, 12],
      );
      expect(c.secondChanceCoinPriceAt(1).currency, Currency.coins);
      expect(c.secondChanceGemPriceAt(2).currency, Currency.gems);
      // Same value at every step at the default rate.
      for (var i = 0; i < 3; i++) {
        expect(
          c.secondChanceGemPriceAt(i).amount * c.coinsPerGem,
          c.secondChanceCoinPriceAt(i).amount,
        );
      }
    });

    test('Second Chance growth is remote-configurable within bounds', () {
      final json = EconomyConfig.defaults.toJson()
        ..['secondChancePriceGrowth'] = 3;
      final c = EconomyConfig.parse(jsonEncode(json));
      expect(c.secondChanceCoinPriceAt(2).amount, 2700);
      for (final bad in [0, 5, 'x']) {
        expect(
          () => EconomyConfig.parse(
            jsonEncode({...json, 'secondChancePriceGrowth': bad}),
          ),
          throwsA(isA<InvalidEconomyConfig>()),
        );
      }
      // Older documents without the key keep the default growth.
      final legacy = EconomyConfig.defaults.toJson()
        ..remove('secondChancePriceGrowth');
      expect(
        EconomyConfig.parse(
          jsonEncode(legacy),
        ).secondChanceCoinPriceAt(1).amount,
        600,
      );
    });
  });

  group('economy config', () {
    test('round-trips through JSON', () {
      final parsed = EconomyConfig.parse(EconomyConfig.defaults.toJsonString());
      expect(parsed.toJson(), EconomyConfig.defaults.toJson());
    });

    test('missing fields keep the defaults; the rate is configurable', () {
      final c = EconomyConfig.parse('{"coinsPerGem": 120}');
      expect(c.coinsPerGem, 120);
      expect(c.coinsForGems(10), 1200);
      expect(c.levelStarCoins, EconomyConfig.defaults.levelStarCoins);
    });

    test('invalid documents are rejected as a whole', () {
      for (final raw in [
        'nope',
        '[]',
        '{"coinsPerGem": 5}',
        '{"coinsPerGem": "100"}',
        '{"dailyRewards": [{"coins": 1}]}',
        '{"infinityMilestones": [{"threshold": 0}]}',
        '{"dailyRewards": [{"gems": 9999},{},{},{},{},{},{}]}',
      ]) {
        expect(
          () => EconomyConfig.parse(raw),
          throwsA(isA<InvalidEconomyConfig>()),
          reason: raw,
        );
      }
    });

    test('gems stay rarer than coins in the default economy', () {
      const c = EconomyConfig.defaults;
      final milestoneGems = [
        ...c.infinityMilestones,
        ...c.starMilestones,
      ].fold(0, (sum, m) => sum + m.gems);
      final levelGems = 30 * c.levelThreeStarGems;
      // Everything a non-paying player can earn without daily rewards.
      expect(milestoneGems + levelGems, lessThan(200));
      expect(c.dailyRewards.where((r) => r.gems > 0), hasLength(1));
    });
  });
}
