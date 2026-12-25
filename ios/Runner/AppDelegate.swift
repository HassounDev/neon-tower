import Flutter
import UIKit

// UIScene lifecycle (required for apps built with the iOS 27 SDK): plugins
// are registered on the implicit engine created by FlutterSceneDelegate.
// Same code as Flutter 3.38's UIScene migration
// (https://flutter.dev/to/uiscene-migration).
@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "ExternalLinksPlugin") {
      ExternalLinksPlugin.register(with: registrar)
    }
  }
}

/// Opens an https page (the privacy policy) outside the app
/// (lib/infrastructure/links/external_links.dart). Answers false when the URL
/// is rejected or iOS cannot open it. Same code as Muslim Prayer.
final class ExternalLinksPlugin: NSObject, FlutterPlugin {
  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "com.allcomp.neontower/external_links",
      binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(ExternalLinksPlugin(), channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard call.method == "open" else {
      result(FlutterMethodNotImplemented)
      return
    }
    let args = call.arguments as? [String: Any]
    guard let text = args?["url"] as? String,
      let url = URL(string: text),
      url.scheme == "https",
      let host = url.host, !host.isEmpty
    else {
      result(false)
      return
    }
    UIApplication.shared.open(url, options: [:]) { opened in
      result(opened)
    }
  }
}
