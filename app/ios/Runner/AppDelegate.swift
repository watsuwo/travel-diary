import Flutter
import GoogleMaps
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // 地図 (google_maps_flutter)。鍵は Maps SDK for iOS だけに使え、このアプリのバンドル ID からだけ使える
    // (Google Cloud の「認証情報」で制限している。docs/release-flow.md 9.5)
    GMSServices.provideAPIKey("AIzaSyA1Ma2yGPNATsGuBTo0sH6iupvIyytz-tU")
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    // 共有シートで届いた文を Dart に渡す (ShareReceiverPlugin.swift)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "ShareReceiverPlugin") {
      ShareReceiverPlugin.register(with: registrar)
    }
  }
}
