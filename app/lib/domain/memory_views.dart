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

/// 地図のピン。行きたい場所ごと (週末の案から作った予定の思い出は、予定ごと) に 1 本にまとめる。
class const MemoryPin({
  /// ピンの ID。行きたい場所の ID か、`plan:{予定の ID}`。
  required final String id,

  /// 場所の名前。
  required final String name,
  required final PlaceLocation location,

  /// その場所の思い出 (新しい順)。
  required final List<Memory> memories,
});

/// 思い出を、行った場所ごとにまとめる。位置は、行きたい場所の位置、なければ思い出の元の予定の位置
/// (週末の案の主役。docs/DESIGN.md「週末の案」の「決めたこと」)。
/// 地図に置けない思い出 (場所がない・消えた・位置がない) の数も返す。
({List<MemoryPin> pins, int unplaced}) memoryPins(
  Iterable<Memory> memories,
  Iterable<Place> places, {
  Iterable<Plan> plans = const [],
}) {
  final placeById = {for (final p in places) p.id: p};
  final planById = {for (final p in plans) p.id: p};
  final grouped =
      <String, ({String name, PlaceLocation at, List<Memory> ms})>{};
  var unplaced = 0;
  for (final m in newestFirst(memories)) {
    final place = placeById[m.placeId];
    final plan = planById[m.planId];
    final (String, String, PlaceLocation)? where = switch ((place, plan)) {
      (Place(location: final at?), _) => (place!.id, place.name, at),
      (_, Plan(location: final at?)) => (
        'plan:${plan!.id}',
        plan.stops.where((s) => s.isMain).firstOrNull?.name ?? plan.title,
        at,
      ),
      _ => null,
    };
    if (where == null) {
      unplaced++;
      continue;
    }
    final (id, name, at) = where;
    (grouped[id] ??= (name: name, at: at, ms: [])).ms.add(m);
  }
  return (
    pins: [
      for (final MapEntry(:key, :value) in grouped.entries)
        MemoryPin(
          id: key,
          name: value.name,
          location: value.at,
          memories: value.ms,
        ),
    ],
    unplaced: unplaced,
  );
}
