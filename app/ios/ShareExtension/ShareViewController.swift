import UIKit
import UniformTypeIdentifiers

/// 共有シートの「おでかけ」。共有された URL・文を com.watsuwo.odekake://share?text=… にしてアプリを開き、すぐ閉じる。
/// 保存の画面はアプリ側 (保存シート) に任せる。データは URL で渡すので、App Group は使わない。
/// 受け取るのは Runner/ShareReceiverPlugin.swift。
@objc(ShareViewController)
final class ShareViewController: UIViewController {
  /// アプリに渡す文の上限 (URL が長くなりすぎないように)。
  private static let maxLength = 2000

  override func viewDidAppear(_ animated: Bool) {
    super.viewDidAppear(animated)
    Task { @MainActor in
      let text = await sharedText()
      if !text.isEmpty, let url = Self.appURL(text: text) {
        openApp(url)
      }
      extensionContext?.completeRequest(returningItems: nil)
    }
  }

  /// 共有された説明文・URL・文をつないだもの。同じものは 1 回だけ。
  private func sharedText() async -> String {
    var parts: [String] = []
    for item in extensionContext?.inputItems as? [NSExtensionItem] ?? [] {
      if let text = item.attributedContentText?.string { parts.append(text) }
      for provider in item.attachments ?? [] {
        if provider.hasItemConformingToTypeIdentifier(UTType.url.identifier),
          let url = try? await provider.loadItem(forTypeIdentifier: UTType.url.identifier) as? URL,
          !url.isFileURL
        {
          parts.append(url.absoluteString)
        } else if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier),
          let text = try? await provider.loadItem(forTypeIdentifier: UTType.plainText.identifier)
            as? String
        {
          parts.append(text)
        }
      }
    }
    var seen = Set<String>()
    let unique = parts.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
      .filter { !$0.isEmpty && seen.insert($0).inserted }
    return String(unique.joined(separator: "\n").prefix(Self.maxLength))
  }

  static func appURL(text: String) -> URL? {
    var components = URLComponents()
    components.scheme = "com.watsuwo.odekake"
    components.host = "share"
    components.queryItems = [URLQueryItem(name: "text", value: text)]
    return components.url
  }

  /// 拡張からは UIApplication.shared を使えないので、レスポンダーチェーンをたどってアプリを開く。
  private func openApp(_ url: URL) {
    var responder: UIResponder? = self
    while let current = responder {
      if let application = current as? UIApplication {
        application.open(url, options: [:], completionHandler: nil)
        return
      }
      responder = current.next
    }
  }
}
