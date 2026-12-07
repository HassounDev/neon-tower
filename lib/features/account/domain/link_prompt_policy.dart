/// Why the app suggests saving the progress with Sign in with Apple.
enum LinkPromptReason { firstPurchase, levelsCompleted }

/// When to suggest linking a guest account (P4-D7): after the first credited
/// purchase or after [levelsThreshold] completed levels, never more than once
/// per [interval], never for an account already linked, never blocking.
abstract final class LinkPromptPolicy {
  static const levelsThreshold = 10;
  static const interval = Duration(days: 7);

  /// The reason to prompt now, or null.
  static LinkPromptReason? reasonToPrompt({
    required bool hasAccount,
    required bool isGuest,
    required bool hasPurchase,
    required int completedLevels,
    required DateTime now,
    DateTime? lastPromptAt,
  }) {
    if (!hasAccount || !isGuest) return null;
    if (lastPromptAt != null && now.difference(lastPromptAt) < interval) {
      return null;
    }
    if (hasPurchase) return LinkPromptReason.firstPurchase;
    if (completedLevels >= levelsThreshold) {
      return LinkPromptReason.levelsCompleted;
    }
    return null;
  }
}
