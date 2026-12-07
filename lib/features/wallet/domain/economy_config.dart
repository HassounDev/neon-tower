import 'dart:convert';

import 'wallet.dart';

/// Every economy number in one validated, remotely tunable object
/// (docs/PHASE3_PLAN.md §4, approved baseline 2026-12-06).
class EconomyConfig {
  const EconomyConfig({
    this.coinsPerGem = 100,
    this.exchangeStepGems = 10,
    this.coinsPerBlock = 1,
    this.coinsPerPerfect = 2,
    this.levelFirstClearCoinsPerWorld = 50,
    this.levelStarCoins = 25,
    this.levelThreeStarGems = 2,
    this.infinityMilestones = const [
      Milestone(threshold: 25, coins: 250, gems: 0),
      Milestone(threshold: 50, coins: 500, gems: 5),
      Milestone(threshold: 100, coins: 1000, gems: 10),
      Milestone(threshold: 200, coins: 2000, gems: 20),
    ],
    this.starMilestones = const [
      Milestone(threshold: 30, coins: 500, gems: 5),
      Milestone(threshold: 60, coins: 1000, gems: 10),
      Milestone(threshold: 90, coins: 2000, gems: 20),
    ],
    this.dailyRewards = const [
      Reward(coins: 100),
      Reward(coins: 150),
      Reward(coins: 200),
      Reward(coins: 250),
      Reward(coins: 300),
      Reward(coins: 400),
      Reward(gems: 5),
    ],
    this.secondChanceCoins = 300,
    this.secondChanceGems = 3,
    this.secondChancePriceGrowth = 2,
  });

  static const defaults = EconomyConfig();

  /// Remote Config parameter holding the JSON form.
  static const parameterKey = 'economy_config';

  /// Gems → Coins rate (default 100: 10 Gems = 1,000 Coins).
  final int coinsPerGem;

  /// Gems are exchanged in multiples of this.
  final int exchangeStepGems;

  final int coinsPerBlock;
  final int coinsPerPerfect;
  final int levelFirstClearCoinsPerWorld;
  final int levelStarCoins;
  final int levelThreeStarGems;
  final List<Milestone> infinityMilestones;
  final List<Milestone> starMilestones;

  /// One reward per day of the 7-day cycle.
  final List<Reward> dailyRewards;

  /// Price of the first Second Chance of a run…
  final int secondChanceCoins;
  final int secondChanceGems;

  /// …multiplied by this for each Second Chance already used in the run
  /// (default 2: 300 → 600 → 1,200 Coins, 3 → 6 → 12 Gems).
  final int secondChancePriceGrowth;

  Price get secondChanceCoinPrice => secondChanceCoinPriceAt(0);
  Price get secondChanceGemPrice => secondChanceGemPriceAt(0);

  /// Price of the next Second Chance when [used] were already bought in the
  /// current run (whatever the payment method).
  Price secondChanceCoinPriceAt(int used) =>
      Price.coins(secondChanceCoins * _growth(used));
  Price secondChanceGemPriceAt(int used) =>
      Price.gems(secondChanceGems * _growth(used));

  int _growth(int used) {
    var factor = 1;
    for (var i = 0; i < used; i++) {
      factor *= secondChancePriceGrowth;
    }
    return factor;
  }

  /// Coins received for [gems] (which must be a positive multiple of the
  /// step).
  int coinsForGems(int gems) {
    if (gems <= 0 || gems % exchangeStepGems != 0) {
      throw InvalidExchange(
        'gems must be a positive multiple of $exchangeStepGems',
      );
    }
    return gems * coinsPerGem;
  }

  Map<String, Object> toJson() => {
    'coinsPerGem': coinsPerGem,
    'exchangeStepGems': exchangeStepGems,
    'coinsPerBlock': coinsPerBlock,
    'coinsPerPerfect': coinsPerPerfect,
    'levelFirstClearCoinsPerWorld': levelFirstClearCoinsPerWorld,
    'levelStarCoins': levelStarCoins,
    'levelThreeStarGems': levelThreeStarGems,
    'infinityMilestones': [for (final m in infinityMilestones) m.toJson()],
    'starMilestones': [for (final m in starMilestones) m.toJson()],
    'dailyRewards': [for (final r in dailyRewards) r.toJson()],
    'secondChanceCoins': secondChanceCoins,
    'secondChanceGems': secondChanceGems,
    'secondChancePriceGrowth': secondChancePriceGrowth,
  };

  String toJsonString() => jsonEncode(toJson());

  /// Parses and validates; missing fields take the defaults, out-of-range
  /// values throw [InvalidEconomyConfig] (the whole document is rejected and
  /// the previous configuration stays active).
  static EconomyConfig parse(String raw) {
    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException catch (e) {
      throw InvalidEconomyConfig('not JSON: ${e.message}');
    }
    if (decoded is! Map<String, Object?>) {
      throw const InvalidEconomyConfig('not an object');
    }
    final json = decoded;
    const d = defaults;
    int read(String key, int fallback, int min, int max) {
      final value = json[key] ?? fallback;
      if (value is! int || value < min || value > max) {
        throw InvalidEconomyConfig('$key must be an int in [$min, $max]');
      }
      return value;
    }

    List<T> readList<T>(
      String key,
      List<T> fallback,
      T Function(Map<String, Object?>) parse, {
      int? exactLength,
    }) {
      final value = json[key];
      if (value == null) return fallback;
      if (value is! List<Object?> ||
          value.any((e) => e is! Map<String, Object?>)) {
        throw InvalidEconomyConfig('$key must be a list of objects');
      }
      if (exactLength != null && value.length != exactLength) {
        throw InvalidEconomyConfig('$key must have $exactLength items');
      }
      return [for (final e in value) parse(e! as Map<String, Object?>)];
    }

    final config = EconomyConfig(
      coinsPerGem: read('coinsPerGem', d.coinsPerGem, 50, 500),
      exchangeStepGems: read('exchangeStepGems', d.exchangeStepGems, 1, 100),
      coinsPerBlock: read('coinsPerBlock', d.coinsPerBlock, 0, 20),
      coinsPerPerfect: read('coinsPerPerfect', d.coinsPerPerfect, 0, 50),
      levelFirstClearCoinsPerWorld: read(
        'levelFirstClearCoinsPerWorld',
        d.levelFirstClearCoinsPerWorld,
        0,
        1000,
      ),
      levelStarCoins: read('levelStarCoins', d.levelStarCoins, 0, 500),
      levelThreeStarGems: read(
        'levelThreeStarGems',
        d.levelThreeStarGems,
        0,
        10,
      ),
      infinityMilestones: readList(
        'infinityMilestones',
        d.infinityMilestones,
        Milestone.fromJson,
      ),
      starMilestones: readList(
        'starMilestones',
        d.starMilestones,
        Milestone.fromJson,
      ),
      dailyRewards: readList(
        'dailyRewards',
        d.dailyRewards,
        Reward.fromJson,
        exactLength: 7,
      ),
      secondChanceCoins: read(
        'secondChanceCoins',
        d.secondChanceCoins,
        1,
        10000,
      ),
      secondChanceGems: read('secondChanceGems', d.secondChanceGems, 1, 100),
      secondChancePriceGrowth: read(
        'secondChancePriceGrowth',
        d.secondChancePriceGrowth,
        1,
        4,
      ),
    );
    return config;
  }
}

class InvalidEconomyConfig implements Exception {
  const InvalidEconomyConfig(this.message);

  final String message;

  @override
  String toString() => 'InvalidEconomyConfig: $message';
}

/// Coins and/or Gems granted together.
class Reward {
  const Reward({this.coins = 0, this.gems = 0})
    : assert(coins >= 0 && gems >= 0);

  static const none = Reward();

  final int coins;
  final int gems;

  bool get isEmpty => coins == 0 && gems == 0;

  Reward operator +(Reward other) =>
      Reward(coins: coins + other.coins, gems: gems + other.gems);

  Map<String, Object> toJson() => {'coins': coins, 'gems': gems};

  static Reward fromJson(Map<String, Object?> json) {
    final coins = json['coins'] ?? 0;
    final gems = json['gems'] ?? 0;
    if (coins is! int || gems is! int || coins < 0 || gems < 0) {
      throw const InvalidEconomyConfig('reward amounts must be ints >= 0');
    }
    if (coins > 100000 || gems > 500) {
      throw const InvalidEconomyConfig('reward too large');
    }
    return Reward(coins: coins, gems: gems);
  }

  @override
  bool operator ==(Object other) =>
      other is Reward && other.coins == coins && other.gems == gems;

  @override
  int get hashCode => Object.hash(coins, gems);

  @override
  String toString() => 'Reward($coins coins, $gems gems)';
}

/// Reached once a counter (best score, total stars) hits [threshold].
class Milestone {
  const Milestone({required this.threshold, this.coins = 0, this.gems = 0});

  final int threshold;
  final int coins;
  final int gems;

  Reward get reward => Reward(coins: coins, gems: gems);

  Map<String, Object> toJson() => {
    'threshold': threshold,
    'coins': coins,
    'gems': gems,
  };

  static Milestone fromJson(Map<String, Object?> json) {
    final threshold = json['threshold'];
    if (threshold is! int || threshold <= 0) {
      throw const InvalidEconomyConfig('milestone threshold must be > 0');
    }
    final reward = Reward.fromJson(json);
    return Milestone(
      threshold: threshold,
      coins: reward.coins,
      gems: reward.gems,
    );
  }
}
