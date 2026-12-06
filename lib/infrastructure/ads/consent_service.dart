import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'google_consent_service.dart';

/// UMP consent status (Google User Messaging Platform).
enum ConsentStatus { unknown, required, notRequired, obtained, error }

/// What UMP decided. Ads are requested only when [canRequestAds] is true;
/// consent is never assumed (errors keep the choice saved by UMP, if any).
class ConsentState {
  const ConsentState({
    required this.status,
    this.canRequestAds = false,
    this.privacyOptionsRequired = false,
    this.error,
  });

  static const unknown = ConsentState(status: ConsentStatus.unknown);

  final ConsentStatus status;
  final bool canRequestAds;

  /// Whether a "privacy choices" entry must be offered (GDPR regions).
  final bool privacyOptionsRequired;
  final String? error;
}

/// Development-only UMP settings (never used in production builds).
class ConsentDebug {
  const ConsentDebug({this.forceEea = false, this.testDeviceIds = const []});

  static const off = ConsentDebug();

  final bool forceEea;
  final List<String> testDeviceIds;
}

abstract interface class ConsentService {
  /// Updates the consent information and shows the consent form if UMP
  /// requires it (each launch). Never throws.
  Future<ConsentState> gather(ConsentDebug debug);

  /// Google's privacy options form (change / withdraw). Never throws.
  Future<ConsentState> showPrivacyOptions();

  /// Clears the stored choice (development tool).
  Future<void> reset();
}

/// Google UMP (overridden with fakes in tests).
final consentServiceProvider = Provider<ConsentService>(
  (ref) => GoogleConsentService(),
);
