// 思い出のタブのアルバムと地図に並べるもの (docs/DESIGN.md の「09 思い出: タイムライン・アルバム・思い出マップ」)。
import 'models.dart';

/// 新しい思い出から並べる (同じ日なら、あとで作ったものを先に)。
List<Memory> newestFirst(Iterable<Memory> memories) =>
    [...memories]..sort((a, b) {
      final byDate = b.date.compareTo(a.date);
      return byDate != 0 ? byDate : b.createdAt.compareTo(a.createdAt);
    });

/// 思い出の通し番号 (切符の「No.12」)。作った順 (切符を発行した順) に 1, 2, 3… と数える。
/// 行った日の順ではないので、前の日の思い出をあとから足したり、日付を直したりしても、ほかの番号は変わらない
/// (2026-12-09。前は行った日の順で、あとから足すと番号がずれた)。消した思い出の番号は詰める。
int memoryNumber(Iterable<Memory> memories, Memory memory) {
  final ordered = [...memories]
    ..sort((a, b) {
      final byCreated = a.createdAt.compareTo(b.createdAt);
      return byCreated != 0 ? byCreated : a.id.compareTo(b.id);
    });
  final i = ordered.indexWhere((m) => m.id == memory.id);
  return i < 0 ? ordered.length + 1 : i + 1;
}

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
    // 行った場所のうち、位置のあるものすべてにピンを立てる (1 回で何か所も回ったとき)
    final located = [
      for (final id in m.placeIds)
        if (placeById[id] case final Place place when place.location != null)
          (place.id, place.name, place.location!),
    ];
    final plan = planById[m.planId];
    final List<(String, String, PlaceLocation)> where = located.isNotEmpty
        ? located
        : switch (plan) {
            Plan(location: final at?) => [
              (
                'plan:${plan.id}',
                plan.stops.where((s) => s.isMain).firstOrNull?.name ??
                    plan.title,
                at,
              ),
            ],
            _ => const [],
          };
    if (where.isEmpty) {
      unplaced++;
      continue;
    }
    for (final (id, name, at) in where) {
      (grouped[id] ??= (name: name, at: at, ms: [])).ms.add(m);
    }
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
