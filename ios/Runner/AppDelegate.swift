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
  }
}
