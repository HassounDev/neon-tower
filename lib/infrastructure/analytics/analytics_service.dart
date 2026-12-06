/// Product analytics, independent of the analytics SDK — same model as
/// Muslim Prayer (docs/FIREBASE_ARCHITECTURE.md §7):
///
/// - collection only with analytics consent (off until then);
/// - only events of the reviewed [AnalyticsEvents.whitelist], with their
///   declared parameters only;
/// - no identifiers, no advertising signals.
///
/// Phase 1 ships the mock adapter only; the Firebase adapter arrives with the
/// Firebase projects (Phase 6).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A reviewed event: its name and the only parameter keys it may carry.
class AnalyticsEvent {
  const AnalyticsEvent(this.name, {this.parameters = const {}});

  final String name;
  final Set<String> parameters;
}

abstract final class AnalyticsEvents {
  /// Custom events enabled in the app. Empty until Phase 6; adding one
  /// requires documenting it in docs/FIREBASE_ARCHITECTURE.md.
  static const List<AnalyticsEvent> whitelist = [];
}

/// Why an event was not sent (tests and debug output).
enum AnalyticsRejection { noConsent, notWhitelisted, parameterNotAllowed }

abstract interface class AnalyticsService {
  /// Applies the consent state; collection follows [granted].
  Future<void> applyConsent({required bool granted});

  /// Logs [event] if consent is granted and the event and its parameters are
  /// whitelisted. Returns the rejection reason, or null when sent.
  Future<AnalyticsRejection?> log(
    AnalyticsEvent event, [
    Map<String, Object> parameters = const {},
  ]);
}

/// Shared gatekeeping for every implementation.
abstract class GuardedAnalyticsService implements AnalyticsService {
  GuardedAnalyticsService({List<AnalyticsEvent>? whitelist})
    : _whitelist = whitelist ?? AnalyticsEvents.whitelist;

  final List<AnalyticsEvent> _whitelist;
  bool _granted = false;

  bool get collecting => _granted;

  @override
  Future<void> applyConsent({required bool granted}) async {
    final wasGranted = _granted;
    _granted = granted;
    await platformApplyConsent(
      granted: granted,
      revoked: wasGranted && !granted,
    );
  }

  @override
  Future<AnalyticsRejection?> log(
    AnalyticsEvent event, [
    Map<String, Object> parameters = const {},
  ]) async {
    if (!_granted) return AnalyticsRejection.noConsent;
    final allowed = _whitelist.where((e) => e.name == event.name).firstOrNull;
    if (allowed == null) return AnalyticsRejection.notWhitelisted;
    if (!parameters.keys.every(allowed.parameters.contains)) {
      return AnalyticsRejection.parameterNotAllowed;
    }
    await platformLog(event.name, parameters);
    return null;
  }

  Future<void> platformApplyConsent({
    required bool granted,
    required bool revoked,
  });

  Future<void> platformLog(String name, Map<String, Object> parameters);
}

/// Mock adapter (no Firebase): keeps the gatekeeping, sends nothing.
class NoopAnalyticsService extends GuardedAnalyticsService {
  NoopAnalyticsService({super.whitelist});

  /// Events that passed the gate (tests).
  final sent = <(String, Map<String, Object>)>[];

  @override
  Future<void> platformApplyConsent({
    required bool granted,
    required bool revoked,
  }) async {}

  @override
  Future<void> platformLog(String name, Map<String, Object> parameters) async =>
      sent.add((name, parameters));
}

final analyticsServiceProvider = Provider<AnalyticsService>(
  (ref) => NoopAnalyticsService(),
);
