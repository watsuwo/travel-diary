// 思い出にするときの写真の候補の並べ方 (docs/DESIGN.md の「08 思い出にする: その日の写真の候補」)。
import 'dart:math' as math;

import 'models.dart';

/// 端末の写真ライブラリの 1 枚 (候補)。中身は持たず、ID と撮った時刻・位置だけ。
class const PhotoCandidate({
  required final String id,
  required final DateTime takenAt,

  /// 撮った位置。写真に位置がなければ null。
  final PlaceLocation? location,
});

/// 場所の近くとみなす距離 (メートル)。
const nearPlaceMeters = 1000.0;

/// 2 点の距離 (メートル。地球を球とみなす)。
double distanceMeters(PlaceLocation a, PlaceLocation b) {
  const r = 6371000.0;
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(b.lat - a.lat);
  final dLng = rad(b.lng - a.lng);
  final h =
      math.pow(math.sin(dLat / 2), 2) +
      math.cos(rad(a.lat)) *
          math.cos(rad(b.lat)) *
          math.pow(math.sin(dLng / 2), 2);
  return 2 * r * math.asin(math.sqrt(h));
}

/// 候補の並べ方。[near] (行きたい場所の位置) の 1km 以内で撮ったものを先に、そのほかは撮った時刻の順。
List<PhotoCandidate> rankCandidates(
  Iterable<PhotoCandidate> photos, {
  PlaceLocation? near,
}) {
  bool isNear(PhotoCandidate p) =>
      near != null &&
      p.location != null &&
      distanceMeters(p.location!, near) <= nearPlaceMeters;
  return [...photos]..sort((a, b) {
    final an = isNear(a), bn = isNear(b);
    if (an != bn) return an ? -1 : 1;
    return a.takenAt.compareTo(b.takenAt);
  });
}
