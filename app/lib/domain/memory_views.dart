// 思い出のタブのアルバムと地図に並べるもの (docs/DESIGN.md の「09 思い出: タイムライン・アルバム・思い出マップ」)。
import 'models.dart';

/// 新しい思い出から並べる (同じ日なら、あとで残したものを先に)。
List<Memory> newestFirst(Iterable<Memory> memories) =>
    [...memories]..sort((a, b) => b.date.compareTo(a.date));

/// アルバムの写真。新しい思い出から、1 つの思い出の写真は残した順。写真のない思い出は出さない。
List<({Memory memory, String path})> albumPhotos(Iterable<Memory> memories) => [
  for (final m in newestFirst(memories))
    for (final path in m.photos) (memory: m, path: path),
];

/// 地図のピン。行きたい場所ごとに 1 本にまとめる。
class const MemoryPin(
  final Place place,

  /// その場所の思い出 (新しい順)。
  final List<Memory> memories,
) {
  PlaceLocation get location => place.location!;
}

/// 思い出を、行った場所 (位置のある行きたい場所) ごとにまとめる。
/// 地図に置けない思い出 (行きたい場所がない・消えた・位置がない) の数も返す。
({List<MemoryPin> pins, int unplaced}) memoryPins(
  Iterable<Memory> memories,
  Iterable<Place> places,
) {
  final byId = {for (final p in places) p.id: p};
  final grouped = <String, List<Memory>>{};
  var unplaced = 0;
  for (final m in newestFirst(memories)) {
    final place = byId[m.placeId];
    if (place?.location == null) {
      unplaced++;
      continue;
    }
    (grouped[place!.id] ??= []).add(m);
  }
  return (
    pins: [
      for (final MapEntry(:key, :value) in grouped.entries)
        MemoryPin(byId[key]!, value),
    ],
    unplaced: unplaced,
  );
}
