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

/// 写真を撮った近くとみなす距離 (メートル)。行った場所の候補に使う。
/// 候補の並べ方 ([nearPlaceMeters]) より狭くする (街なかでは 1km 以内に行きたい場所がいくつもあり、行っていない場所まで出るため)。
const visitedNearMeters = 300.0;

/// 写真を撮った近くにある行きたい場所 (行った場所の候補)。[exclude] (もう選んである場所) と、位置のない場所は除く。
/// 近くで撮った写真の多い順、同じなら近い順に [limit] 件まで。写真の位置は端末の外に送らない (ここで比べるだけ)。
List<Place> placesNearPhotos(
  Iterable<PhotoCandidate> photos,
  Iterable<Place> places, {
  Set<String> exclude = const {},
  int limit = 3,
}) {
  final spots = [for (final p in photos) ?p.location];
  if (spots.isEmpty) return const [];
  final scored = <({Place place, int count, double nearest})>[];
  for (final place in places) {
    final at = place.location;
    if (at == null || exclude.contains(place.id)) continue;
    var count = 0;
    var nearest = double.infinity;
    for (final s in spots) {
      final d = distanceMeters(s, at);
      if (d <= visitedNearMeters) count++;
      nearest = math.min(nearest, d);
    }
    if (count > 0) scored.add((place: place, count: count, nearest: nearest));
  }
  scored.sort(
    (a, b) => a.count != b.count
        ? b.count.compareTo(a.count)
        : a.nearest.compareTo(b.nearest),
  );
  return [for (final s in scored.take(limit)) s.place];
}

/// 写真を撮った場所のまとまり。[center] はまとまりの最初の写真の位置、[count] は近くで撮った枚数。
typedef PhotoSpot = ({PlaceLocation center, int count});

/// 写真の位置を、[radius] メートル以内ごとにまとめる (撮った枚数の多い順)。位置のない写真は数えない。
List<PhotoSpot> photoSpots(
  Iterable<PhotoCandidate> photos, {
  double radius = 150,
}) {
  final spots = <({PlaceLocation center, int count})>[];
  for (final p in photos) {
    final at = p.location;
    if (at == null) continue;
    final i = spots.indexWhere((s) => distanceMeters(s.center, at) <= radius);
    if (i < 0) {
      spots.add((center: at, count: 1));
    } else {
      spots[i] = (center: spots[i].center, count: spots[i].count + 1);
    }
  }
  return spots..sort((a, b) => b.count.compareTo(a.count));
}

/// 行きたい場所のどれからも離れている (近くに保存した場所がない) 写真の場所。近くの施設を探して、新しい場所の候補にする。
/// 枚数の多い順に [limit] か所まで。
List<PhotoSpot> unsavedPhotoSpots(
  Iterable<PhotoCandidate> photos,
  Iterable<Place> places, {
  int limit = 3,
}) {
  final saved = [for (final p in places) ?p.location];
  return [
    for (final s in photoSpots(photos))
      if (!saved.any((at) => distanceMeters(s.center, at) <= visitedNearMeters))
        s,
  ].take(limit).toList();
}
