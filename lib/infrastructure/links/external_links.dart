import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Public web pages the app links to.
abstract final class AppLinks {
  /// Also the App Store Connect privacy policy URL: keep them identical.
  static final privacyPolicy = Uri.parse(
    'https://hassoundev.github.io/privacy.html',
  );
}

/// Opens a web page outside the app.
abstract interface class ExternalLinkOpener {
  /// False when the page could not be opened. Never throws.
  Future<bool> open(Uri url);
}

/// Native implementation (`AppDelegate.swift`: `UIApplication.open`), same as
/// Muslim Prayer. Only `https` URLs are accepted, on both sides.
class MethodChannelExternalLinkOpener implements ExternalLinkOpener {
  const MethodChannelExternalLinkOpener();

  static const channel = MethodChannel('com.allcomp.neontower/external_links');

  @override
  Future<bool> open(Uri url) async {
    if (url.scheme != 'https' || url.host.isEmpty) return false;
    try {
      return await channel.invokeMethod<bool>('open', {'url': '$url'}) ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}

final externalLinkOpenerProvider = Provider<ExternalLinkOpener>(
  (ref) => const MethodChannelExternalLinkOpener(),
);
