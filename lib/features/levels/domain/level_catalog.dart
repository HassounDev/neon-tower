import 'level_definition.dart';

/// All levels in play order (world 1 level 1 first).
class LevelCatalog {
  LevelCatalog(List<LevelDefinition> levels)
    : levels = List.unmodifiable(levels),
      _byId = {for (final level in levels) level.id: level},
      worldCount = levels.isEmpty
          ? 0
          : levels.map((l) => l.world).reduce((a, b) => a > b ? a : b) {
    assert(_byId.length == levels.length, 'level ids must be unique');
  }

  final List<LevelDefinition> levels;
  final Map<String, LevelDefinition> _byId;
  final int worldCount;

  LevelDefinition? byId(String id) => _byId[id];

  int indexOf(String id) => levels.indexWhere((l) => l.id == id);

  List<LevelDefinition> world(int world) =>
      levels.where((l) => l.world == world).toList();

  /// The level after [id] in play order, or null after the last one.
  LevelDefinition? next(String id) {
    final index = indexOf(id);
    return index < 0 || index + 1 >= levels.length ? null : levels[index + 1];
  }

  int get maxStars => levels.length * 3;
}

/// Saved stars per level id (0–3; missing = not completed).
class LevelProgress {
  const LevelProgress(this.stars);

  static const empty = LevelProgress({});

  final Map<String, int> stars;

  int starsOf(String id) => stars[id] ?? 0;

  bool isCompleted(String id) => starsOf(id) > 0;

  int get totalStars => stars.values.fold(0, (sum, s) => sum + s);

  int starsInWorld(LevelCatalog catalog, int world) =>
      catalog.world(world).fold(0, (sum, l) => sum + starsOf(l.id));

  /// Levels unlock in order: the first is always open, every other one once
  /// the previous level is completed (this also opens the next world).
  bool isUnlocked(LevelCatalog catalog, String id) {
    final index = catalog.indexOf(id);
    if (index < 0) return false;
    if (index == 0) return true;
    return isCompleted(catalog.levels[index - 1].id);
  }

  /// The first unlocked level not yet completed (or the last level).
  String? nextToPlay(LevelCatalog catalog) {
    for (final level in catalog.levels) {
      if (!isCompleted(level.id)) return level.id;
    }
    return catalog.levels.isEmpty ? null : catalog.levels.last.id;
  }

  /// Keeps the best result: stars never go down.
  LevelProgress withResult(String id, int newStars) {
    if (newStars <= starsOf(id)) return this;
    return LevelProgress({...stars, id: newStars.clamp(0, 3)});
  }

  @override
  bool operator ==(Object other) =>
      other is LevelProgress &&
      other.stars.length == stars.length &&
      stars.entries.every((e) => other.stars[e.key] == e.value);

  @override
  int get hashCode => Object.hashAllUnordered(
    stars.entries.map((e) => Object.hash(e.key, e.value)),
  );
}

/// Persists [LevelProgress]. Implemented in the data layer.
abstract interface class LevelProgressRepository {
  /// Synchronous: the level map shows saved stars on its first frame.
  LevelProgress load();

  Future<void> save(LevelProgress progress);
}
