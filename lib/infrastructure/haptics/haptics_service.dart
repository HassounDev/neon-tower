import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Haptic feedback, independent of the platform API. Callers decide whether
/// haptics are enabled (user setting); this service only plays them.
abstract interface class HapticsService {
  /// UI selection change (toggles, menu taps).
  Future<void> selection();

  /// Block placed.
  Future<void> light();

  /// Perfect stack.
  Future<void> medium();

  /// Game over.
  Future<void> heavy();
}

/// iOS Taptic Engine through Flutter's built-in [HapticFeedback] (no
/// dependency).
class FlutterHapticsService implements HapticsService {
  const FlutterHapticsService();

  @override
  Future<void> selection() => HapticFeedback.selectionClick();

  @override
  Future<void> light() => HapticFeedback.lightImpact();

  @override
  Future<void> medium() => HapticFeedback.mediumImpact();

  @override
  Future<void> heavy() => HapticFeedback.heavyImpact();
}

/// Silent implementation (tests, previews).
class NoopHapticsService implements HapticsService {
  const NoopHapticsService();

  @override
  Future<void> selection() async {}

  @override
  Future<void> light() async {}

  @override
  Future<void> medium() async {}

  @override
  Future<void> heavy() async {}
}

final hapticsServiceProvider = Provider<HapticsService>(
  (ref) => const FlutterHapticsService(),
);
