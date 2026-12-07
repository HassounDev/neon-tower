import 'dart:async';

import 'package:google_mobile_ads/google_mobile_ads.dart' as gma;

import 'consent_service.dart';

/// Google User Messaging Platform, bundled with google_mobile_ads. The GDPR
/// message lists every active mediation partner (AdMob › Privacy &
/// messaging); the official adapters read the resulting TCF / AC strings.
class GoogleConsentService implements ConsentService {
  gma.ConsentInformation get _info => gma.ConsentInformation.instance;

  @override
  Future<ConsentState> gather(ConsentDebug debug) async {
    try {
      final params = gma.ConsentRequestParameters(
        consentDebugSettings: debug.forceEea || debug.testDeviceIds.isNotEmpty
            ? gma.ConsentDebugSettings(
                debugGeography: debug.forceEea
                    ? gma.DebugGeography.debugGeographyEea
                    : gma.DebugGeography.debugGeographyDisabled,
                testIdentifiers: debug.testDeviceIds,
              )
            : null,
      );
      final updated = Completer<String?>();
      _info.requestConsentInfoUpdate(
        params,
        () => updated.complete(null),
        (e) => updated.complete('${e.errorCode} ${e.message}'),
      );
      final updateError = await updated.future;
      if (updateError != null) return _state(error: updateError);

      final form = Completer<String?>();
      unawaited(
        gma.ConsentForm.loadAndShowConsentFormIfRequired(
          (e) =>
              form.complete(e == null ? null : '${e.errorCode} ${e.message}'),
        ),
      );
      return _state(error: await form.future);
    } on Object catch (e) {
      return _state(error: '$e');
    }
  }

  @override
  Future<ConsentState> showPrivacyOptions() async {
    try {
      final done = Completer<String?>();
      unawaited(
        gma.ConsentForm.showPrivacyOptionsForm(
          (e) =>
              done.complete(e == null ? null : '${e.errorCode} ${e.message}'),
        ),
      );
      return _state(error: await done.future);
    } on Object catch (e) {
      return _state(error: '$e');
    }
  }

  @override
  Future<void> reset() => _info.reset();

  Future<ConsentState> _state({String? error}) async {
    try {
      final canRequest = await _info.canRequestAds();
      final status = await _info.getConsentStatus();
      final options = await _info.getPrivacyOptionsRequirementStatus();
      return ConsentState(
        status: error != null
            ? ConsentStatus.error
            : switch (status) {
                gma.ConsentStatus.obtained => ConsentStatus.obtained,
                gma.ConsentStatus.notRequired => ConsentStatus.notRequired,
                gma.ConsentStatus.required => ConsentStatus.required,
                gma.ConsentStatus.unknown => ConsentStatus.unknown,
              },
        // A choice saved in an earlier session still applies after an
        // error (Google's guidance); no choice means no ads.
        canRequestAds: canRequest,
        privacyOptionsRequired:
            options == gma.PrivacyOptionsRequirementStatus.required,
        error: error,
      );
    } on Object catch (e) {
      return ConsentState(status: ConsentStatus.error, error: '$e');
    }
  }
}
