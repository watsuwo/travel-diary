import Flutter
import UIKit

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
    // 共有シートで届いた文を Dart に渡す (ShareReceiverPlugin.swift)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "ShareReceiverPlugin") {
      ShareReceiverPlugin.register(with: registrar)
    }
  }
}
