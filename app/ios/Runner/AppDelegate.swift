import Flutter
import GoogleMaps
import MapKit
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
    // 写真を撮った位置の近くの施設を探す (lib/data/nearby_places.dart)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "NearbyPlacesPlugin") {
      NearbyPlacesPlugin.register(with: registrar)
    }
  }
}

/// 位置の近くの施設 (お店・観光地など) を、MapKit の MKLocalPointsOfInterestRequest で探す。
/// 思い出にするときの「写真を撮った近くの場所」に使う (docs/DESIGN.md「08 思い出にする: 写真の場所から行った場所の候補」)。
/// キーも料金も要らない。位置は Apple の地図サービスに送られる (地図の検索と同じ)。
final class NearbyPlacesPlugin: NSObject, FlutterPlugin {
  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "com.watsuwo.odekake/nearby", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(NearbyPlacesPlugin(), channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard call.method == "pointsOfInterest",
      let args = call.arguments as? [String: Any],
      let lat = args["lat"] as? Double, let lng = args["lng"] as? Double
    else {
      result(FlutterMethodNotImplemented)
      return
    }
    let radius = args["radius"] as? Double ?? 100
    let center = CLLocationCoordinate2D(latitude: lat, longitude: lng)
    let request = MKLocalPointsOfInterestRequest(center: center, radius: radius)
    // 駐車場・ATM・トイレなど、行った場所として残さないものは除く
    request.pointOfInterestFilter = MKPointOfInterestFilter(excluding: [
      .parking, .atm, .restroom, .evCharger, .gasStation, .police, .fireStation,
      .bank, .postOffice, .pharmacy, .hospital, .school, .university, .laundry,
    ])
    MKLocalSearch(request: request).start { response, _ in
      let here = CLLocation(latitude: lat, longitude: lng)
      let items: [[String: Any]] = (response?.mapItems ?? []).compactMap { item in
        guard let name = item.name, !name.isEmpty else { return nil }
        let at = item.placemark.coordinate
        return [
          "name": name,
          "lat": at.latitude,
          "lng": at.longitude,
          "category": item.pointOfInterestCategory?.rawValue ?? "",
          "address": item.placemark.title ?? "",
          "distance": here.distance(from: CLLocation(latitude: at.latitude, longitude: at.longitude)),
        ]
      }
      DispatchQueue.main.async { result(items) }
    }
  }
}
