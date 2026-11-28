import Flutter
import UIKit

/// 共有拡張 (ShareExtension) が com.watsuwo.odekake://share?text=… でアプリを開いたときに、共有された文を Dart に渡す
/// (lib/data/share_receiver.dart)。Dart は takeShared で起動のきっかけになった分を受け取り、そのあとは shared で届く。
/// Dart が聞き始めるまで (ペアリングの前など) に届いた分は持っておく。
final class ShareReceiverPlugin: NSObject, FlutterPlugin, FlutterSceneLifeCycleDelegate {
  static let scheme = "com.watsuwo.odekake"

  private let channel: FlutterMethodChannel
  private var pending: String?
  private var listening = false

  init(channel: FlutterMethodChannel) {
    self.channel = channel
  }

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "com.watsuwo.odekake/share", binaryMessenger: registrar.messenger())
    let instance = ShareReceiverPlugin(channel: channel)
    registrar.addMethodCallDelegate(instance, channel: channel)
    registrar.addSceneDelegate(instance)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "takeShared":
      listening = true
      result(pending)
      pending = nil
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // 閉じていたアプリが共有で開かれたとき
  func scene(
    _ scene: UIScene, willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions?
  ) -> Bool {
    guard let contexts = connectionOptions?.urlContexts else { return false }
    return receive(contexts)
  }

  // 開いていたアプリが共有で前に出たとき
  func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) -> Bool {
    receive(URLContexts)
  }

  private func receive(_ contexts: Set<UIOpenURLContext>) -> Bool {
    guard let text = contexts.lazy.compactMap({ Self.sharedText(from: $0.url) }).first else {
      return false
    }
    if listening {
      channel.invokeMethod("shared", arguments: text)
    } else {
      pending = text
    }
    return true
  }

  /// com.watsuwo.odekake://share?text=… の text。違う URL なら nil。
  static func sharedText(from url: URL) -> String? {
    guard url.scheme == scheme, url.host == "share",
      let text = URLComponents(url: url, resolvingAgainstBaseURL: false)?
        .queryItems?.first(where: { $0.name == "text" })?.value,
      !text.isEmpty
    else { return nil }
    return text
  }
}
