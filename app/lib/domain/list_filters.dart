// 行きたい場所と思い出の一覧の、探す・絞り込む・並べ替える (docs/DESIGN.md「04 行きたい: 探す・絞り込む・並べ替える」
// 「09 思い出の一覧: 探す・並べ替える」)。画面から切り離した決まりだけを置く。
import 'dart:math';

import 'memory_views.dart';
import 'models.dart';
import 'search.dart';

/// 行きたい場所の並べ替え。
enum PlaceSort {
  /// 新しく保存した順 (はじめ)。
  newest,

  /// 古く保存した順。
  oldest,

  /// 週末の案の出かける駅から近い順。駅を決めたペアだけ。位置のない場所は最後。
  nearStation;

  static PlaceSort fromName(String? name) =>
      values.firstWhere((s) => s.name == name, orElse: () => newest);
}

/// 地域の選び方。[prefecture] だけなら都道府県ごと、[city] もあればその市区町村。
/// どちらも null なら「地域なし」(位置がない・地域を出せていない場所)。
class const AreaChoice({final String? prefecture, final String? city}) {
  static const none = AreaChoice();

  bool matches(PlaceArea? area) => switch ((prefecture, city)) {
    (null, _) => area == null,
    (final p?, null) => area?.prefecture == p,
    (final p?, final c?) => area?.prefecture == p && area?.city == c,
  };

  @override
  bool operator ==(Object other) =>
      other is AreaChoice &&
      other.prefecture == prefecture &&
      other.city == city;

  @override
  int get hashCode => Object.hash(prefecture, city);
}

/// 行きたい場所の絞り込み。どれも空なら絞り込まない。条件どうしは「かつ」、1 つの条件の中は「または」。
class const PlaceFilter({
  final String query = '',
  final Set<PlaceTag> tags = const {},

  /// 「タグなし」の場所も出す (タグの条件の 1 つ。タグの札と「または」)。
  final bool untagged = false,
  final Set<AreaChoice> areas = const {},

  /// 保存した人の uid。
  final Set<String> addedBy = const {},
}) {
  static const empty = PlaceFilter();

  /// 何か条件がかかっているか (「条件を外す」を出すか)。
  bool get isActive =>
      query.trim().isNotEmpty ||
      tags.isNotEmpty ||
      untagged ||
      areas.isNotEmpty ||
      addedBy.isNotEmpty;

  /// タグの条件に合うか。何も選んでいなければ全部。選んだタグのどれか、または「タグなし」。
  bool matchesTag(PlaceTag? tag) =>
      (tags.isEmpty && !untagged) ||
      (tag == null ? untagged : tags.contains(tag));

  /// [tagLabel] (画面に出ているタグの名前) があれば、それも探す文字の対象にする (「ご飯」で探せるように)。
  bool matches(Place p, {String? tagLabel}) =>
      matchesTag(p.tag) &&
      (areas.isEmpty || areas.any((a) => a.matches(p.area))) &&
      (addedBy.isEmpty || addedBy.contains(p.addedBy)) &&
      matchesSearch(query, [
        p.name,
        if (p.area case final area?) area.label,
        p.address,
        ?tagLabel,
      ]);

  PlaceFilter copyWith({
    String? query,
    Set<PlaceTag>? tags,
    bool? untagged,
    Set<AreaChoice>? areas,
    Set<String>? addedBy,
  }) => PlaceFilter(
    query: query ?? this.query,
    tags: tags ?? this.tags,
    untagged: untagged ?? this.untagged,
    areas: areas ?? this.areas,
    addedBy: addedBy ?? this.addedBy,
  );
}

/// [sort] の順に並べる。駅から近い順は [station] がなければ新しい順にする。
List<Place> sortPlaces(
  Iterable<Place> places,
  PlaceSort sort, {
  PlaceLocation? station,
}) {
  int newest(Place a, Place b) => b.createdAt.compareTo(a.createdAt);
  final list = [...places];
  switch (sort) {
    case PlaceSort.newest:
      list.sort(newest);
    case PlaceSort.oldest:
      list.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    case PlaceSort.nearStation when station == null:
      list.sort(newest);
    case PlaceSort.nearStation:
      final d = {
        for (final p in list)
          p.id: p.location == null ? null : distanceKm(station!, p.location!),
      };
      list.sort((a, b) {
        final da = d[a.id], db = d[b.id];
        if (da == null && db == null) return newest(a, b);
        if (da == null) return 1;
        if (db == null) return -1;
        return da.compareTo(db);
      });
  }
  return list;
}

/// 2 点の直線の距離 (km)。
double distanceKm(PlaceLocation a, PlaceLocation b) {
  const r = 6371.0;
  double rad(double d) => d * pi / 180;
  final dLat = rad(b.lat - a.lat), dLng = rad(b.lng - a.lng);
  final h =
      pow(sin(dLat / 2), 2) +
      cos(rad(a.lat)) * cos(rad(b.lat)) * pow(sin(dLng / 2), 2);
  return 2 * r * asin(sqrt(h));
}

/// 地域のシートに並べる都道府県と、その下の市区町村 (件数つき)。保存した場所がある地域だけ。
/// 都道府県も市区町村も、多い順 (同じなら名前の順)。
class const AreaGroup({
  required final String prefecture,
  required final int count,
  required final List<({String city, int count})> cities,
});

({List<AreaGroup> groups, int noArea}) areaGroups(Iterable<Place> places) {
  final byPref = <String, Map<String, int>>{};
  var noArea = 0;
  for (final p in places) {
    final area = p.area;
    if (area == null) {
      noArea++;
      continue;
    }
    final cities = byPref.putIfAbsent(area.prefecture, () => {});
    cities[area.city] = (cities[area.city] ?? 0) + 1;
  }
  int byCount(int ca, int cb, String na, String nb) =>
      ca != cb ? cb.compareTo(ca) : na.compareTo(nb);
  final groups = [
    for (final MapEntry(key: pref, value: cities) in byPref.entries)
      AreaGroup(
        prefecture: pref,
        count: cities.values.fold(0, (s, n) => s + n),
        cities: [
          for (final MapEntry(key: city, value: n) in cities.entries)
            if (city.isNotEmpty) (city: city, count: n),
        ]..sort((a, b) => byCount(a.count, b.count, a.city, b.city)),
      ),
  ]..sort((a, b) => byCount(a.count, b.count, a.prefecture, b.prefecture));
  return (groups: groups, noArea: noArea);
}

/// 思い出の並べ替え。
enum MemorySort {
  /// 新しい順 (はじめ)。
  newest,

  /// 古い順。
  oldest;

  static MemorySort fromName(String? name) =>
      values.firstWhere((s) => s.name == name, orElse: () => newest);
}

/// 思い出を [query] で絞り、[sort] の順に並べる。題名と、行った場所 (付けた行きたい場所) の名前を探す。
List<Memory> filterMemories(
  Iterable<Memory> memories,
  Iterable<Place> places, {
  String query = '',
  MemorySort sort = MemorySort.newest,
}) {
  final nameById = {for (final p in places) p.id: p.name};
  final matched = memories.where(
    (m) => matchesSearch(query, [
      m.title,
      for (final id in m.placeIds) ?nameById[id],
    ]),
  );
  final ordered = newestFirst(matched);
  return sort == MemorySort.newest ? ordered : ordered.reversed.toList();
}
