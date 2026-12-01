// 地図で位置を決める画面の検索。端末の住所検索 (iOS は CLGeocoder、Android は Geocoder) を使う。
// 無料でキーも要らないが、住所・駅・有名な場所向けで、小さなお店の名前は出ないことが多い。
// Places API・Geocoding API は従量課金なので使わない (docs/PRODUCT.md「システム構成」)。
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geocoding/geocoding.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';

/// 検索で見つかった位置と、一覧に出す名前 (住所など)。
typedef PlaceSearchResult = ({String label, PlaceLocation location});

/// [query] で探す。見つからなければ空。[locale] の言葉で名前を返す。
typedef PlaceSearch = Future<List<PlaceSearchResult>> Function(
  String query,
  Locale locale,
);

/// 一覧に出すのは、この数まで。
const placeSearchLimit = 5;

/// 端末の住所検索。テストでは差し替える。
final placeSearchProvider = Provider<PlaceSearch>((ref) => deviceSearch);

Future<List<PlaceSearchResult>> deviceSearch(
  String query,
  Locale locale,
) async {
  final geocoding = Geocoding(locale: locale);
  final List<Location> found;
  try {
    found = await geocoding.locationFromAddress(query);
  } on Exception {
    // 見つからないときも例外になる (NoResultFoundException など)
    return const [];
  }
  final results = <PlaceSearchResult>[];
  for (final at in found.take(placeSearchLimit)) {
    final location = PlaceLocation(at.latitude, at.longitude);
    var label = query;
    try {
      final marks = await geocoding.placemarkFromCoordinates(
        at.latitude,
        at.longitude,
      );
      if (marks.firstOrNull case final m?) {
        label = placemarkLabel(m, fallback: query);
      }
    } on Exception {
      // 名前が取れなくても、位置は使える
    }
    results.add((label: label, location: location));
  }
  return results;
}

/// 住所の部品を、一覧に出す 1 行にする (「神奈川県 鎌倉市 御成町」など)。
/// 名前 (name) は、近くの別の施設の名前になることがある (鎌倉駅を探して「鎌倉市役所」) ので使わない。
String placemarkLabel(Placemark m, {required String fallback}) {
  final parts = <String>[
    for (final s in [
      m.administrativeArea,
      m.locality,
      m.subLocality,
      m.thoroughfare,
    ])
      if (s != null && s.trim().isNotEmpty) s.trim(),
  ];
  return parts.isEmpty ? fallback : parts.toSet().join(' ');
}

/// 位置から、都道府県と市区町村を出す。出せなければ null (圏外・見つからないなど)。
typedef PlaceAreaLookup = Future<PlaceArea?> Function(
  PlaceLocation location,
  Locale locale,
);

/// 端末の住所検索で地域を出す。テストでは差し替える。
final placeAreaLookupProvider = Provider<PlaceAreaLookup>(
  (ref) => deviceAreaLookup,
);

Future<PlaceArea?> deviceAreaLookup(
  PlaceLocation location,
  Locale locale,
) async {
  final List<Placemark> marks;
  try {
    marks = await Geocoding(locale: locale)
        .placemarkFromCoordinates(location.lat, location.lng);
  } on Exception {
    return null;
  }
  final mark = marks.firstOrNull;
  return mark == null ? null : placemarkArea(mark);
}

/// 住所の部品から地域を取る。都道府県 (administrativeArea) がなければ null。
/// 市区町村は locality、なければ subAdministrativeArea。
PlaceArea? placemarkArea(Placemark m) {
  final prefecture = m.administrativeArea?.trim() ?? '';
  if (prefecture.isEmpty) return null;
  final locality = m.locality?.trim() ?? '';
  final sub = m.subAdministrativeArea?.trim() ?? '';
  return PlaceArea(
    prefecture: prefecture,
    city: locality.isNotEmpty ? locality : sub,
  );
}
