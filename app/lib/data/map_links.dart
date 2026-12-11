import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../domain/models.dart';

/// 地図のアプリで開く先。位置があれば位置で、なければ名前と住所で探す。
typedef MapTarget = ({String name, String address, PlaceLocation? location});

/// 開く地図のアプリ (docs/DESIGN.md「07 予定の詳細と地図アプリ」)。
enum MapApp {
  /// iPhone の Google マップのアプリ (comgooglemaps://)
  googleApp,

  /// Apple マップ
  apple,

  /// Google マップのウェブの URL (Android では Google マップのアプリが開く)
  googleWeb,
}

final _googleApp = Uri.parse('comgooglemaps://');

String _query(MapTarget t) => switch (t) {
  (location: final at?, name: _, address: _) => '${at.lat},${at.lng}',
  (address: final a, name: final n, location: null) when a.isNotEmpty =>
    '$n $a',
  _ => t.name,
};

/// 道順の行き先。位置か住所がなければ null (名前だけでは行き先が定まらない)。
String? _destination(MapTarget t) => t.location != null
    ? '${t.location!.lat},${t.location!.lng}'
    : t.address.isNotEmpty
    ? t.address
    : null;

/// 地図で見る URL。
Uri mapSearchUri(MapApp app, MapTarget t) => switch (app) {
  MapApp.googleApp => _googleApp.replace(queryParameters: {'q': _query(t)}),
  MapApp.apple => Uri.https('maps.apple.com', '/', {
    if (t.location case final at?) ...{
      'll': '${at.lat},${at.lng}',
      'q': t.name,
    } else
      'q': _query(t),
  }),
  MapApp.googleWeb => Uri.https('www.google.com', '/maps/search/', {
    'api': '1',
    'query': _query(t),
  }),
};

/// 今いる場所からの道順の URL。行き先が定まらなければ null。
Uri? mapRouteUri(MapApp app, MapTarget t) {
  final to = _destination(t);
  if (to == null) return null;
  return switch (app) {
    MapApp.googleApp => _googleApp.replace(queryParameters: {'daddr': to}),
    MapApp.apple => Uri.https('maps.apple.com', '/', {'daddr': to}),
    MapApp.googleWeb => Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'destination': to,
    }),
  };
}

/// 道順を出せるか (位置か住所がある)。
bool canRoute(MapTarget t) => _destination(t) != null;

/// 地図のアプリを開く。[route] なら今いる場所からの道順。
typedef MapOpener = Future<void> Function(MapTarget target, {bool route});

/// 端末の地図のアプリを開く。テストでは差し替える。
final mapOpenerProvider = Provider<MapOpener>((ref) => openDeviceMap);

/// iPhone は Google マップが入っていればそれ、なければ Apple マップ。Android は Google マップ。
Future<void> openDeviceMap(MapTarget target, {bool route = false}) async {
  var app = MapApp.googleWeb;
  if (defaultTargetPlatform == TargetPlatform.iOS) {
    // Info.plist の LSApplicationQueriesSchemes に comgooglemaps を入れてある
    final hasGoogle = await canLaunchUrl(_googleApp);
    app = hasGoogle ? MapApp.googleApp : MapApp.apple;
  }
  final uri = route ? mapRouteUri(app, target) : mapSearchUri(app, target);
  if (uri == null) return;
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}
