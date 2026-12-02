import 'package:flutter_test/flutter_test.dart';
import 'package:odekake_techo/domain/list_filters.dart';
import 'package:odekake_techo/domain/models.dart';

Place place(
  String id, {
  String name = '場所',
  PlaceTag? tag = PlaceTag.food,
  String by = 'me',
  int day = 1,
  PlaceArea? area,
  PlaceLocation? at,
}) => Place(
  id: id,
  name: name,
  tag: tag,
  addedBy: by,
  createdAt: DateTime(2024, 5, day),
  updatedAt: DateTime(2024, 5, day),
  area: area,
  location: at,
);

const kamakura = PlaceArea(prefecture: '神奈川県', city: '鎌倉市');
const yokohama = PlaceArea(prefecture: '神奈川県', city: '横浜市');
const shibuya = PlaceArea(prefecture: '東京都', city: '渋谷区');
const nagoya = PlaceArea(prefecture: '愛知県', city: '名古屋市');

void main() {
  group('行きたい場所の絞り込み', () {
    final places = [
      place('a', name: '海辺のカフェ', area: kamakura),
      place('b', name: '中華街', tag: PlaceTag.sightseeing, area: yokohama),
      place('c', name: 'パン屋', tag: PlaceTag.shop, by: 'you', area: shibuya),
      place('d', name: '高尾山', tag: PlaceTag.nature),
      place('e', name: '名前だけの場所', tag: null, area: nagoya),
    ];
    List<String> ids(PlaceFilter f) => [
      for (final p in places)
        if (f.matches(p)) p.id,
    ];

    test('条件がなければ全部。条件をかけると isActive', () {
      expect(ids(PlaceFilter.empty), ['a', 'b', 'c', 'd', 'e']);
      expect(PlaceFilter.empty.isActive, isFalse);
      expect(PlaceFilter(query: '  ').isActive, isFalse);
      expect(PlaceFilter(tags: {PlaceTag.food}).isActive, isTrue);
    });

    test('「タグなし」は、タグの札と「または」。タグを付けていない場所だけを出せる', () {
      expect(PlaceFilter(untagged: true).isActive, isTrue);
      expect(ids(PlaceFilter(untagged: true)), ['e']);
      expect(ids(PlaceFilter(untagged: true, tags: {PlaceTag.nature})), [
        'd',
        'e',
      ]);
      // タグの札だけなら、タグなしは出ない
      expect(ids(PlaceFilter(tags: {PlaceTag.food})), ['a']);
    });

    test('名前と地域で探す', () {
      expect(ids(PlaceFilter(query: 'ぱん')), ['c']);
      expect(ids(PlaceFilter(query: '神奈川')), ['a', 'b']);
      expect(ids(PlaceFilter(query: '鎌倉 カフェ')), ['a']);
    });

    test('タグ・地域・保存した人は、中は「または」、条件どうしは「かつ」', () {
      expect(ids(PlaceFilter(tags: {PlaceTag.shop, PlaceTag.nature})), [
        'c',
        'd',
      ]);
      expect(ids(PlaceFilter(areas: {const AreaChoice(prefecture: '神奈川県')})), [
        'a',
        'b',
      ]);
      expect(
        ids(
          PlaceFilter(
            areas: {const AreaChoice(prefecture: '神奈川県', city: '横浜市')},
          ),
        ),
        ['b'],
      );
      expect(ids(PlaceFilter(areas: {AreaChoice.none})), ['d']);
      expect(ids(PlaceFilter(addedBy: {'you'})), ['c']);
      expect(
        ids(
          PlaceFilter(
            tags: {PlaceTag.food},
            areas: {const AreaChoice(prefecture: '神奈川県')},
          ),
        ),
        ['a'],
      );
    });
  });

  group('行きたい場所の並べ替え', () {
    const station = PlaceLocation(35.6812, 139.7671); // 東京駅
    final places = [
      place(
        'old',
        day: 1,
        at: const PlaceLocation(35.6586, 139.7454),
      ), // 東京タワー (約 3km)
      place('new', day: 3), // 位置なし
      place(
        'mid',
        day: 2,
        at: const PlaceLocation(35.6852, 139.7528),
      ), // 皇居 (約 1.4km)
    ];
    List<String> ids(PlaceSort s, {PlaceLocation? at}) => [
      for (final p in sortPlaces(places, s, station: at)) p.id,
    ];

    test('新しく保存した順・古く保存した順', () {
      expect(ids(PlaceSort.newest), ['new', 'mid', 'old']);
      expect(ids(PlaceSort.oldest), ['old', 'mid', 'new']);
    });

    test('駅から近い順。位置のない場所は最後。駅がなければ新しい順', () {
      expect(ids(PlaceSort.nearStation, at: station), ['mid', 'old', 'new']);
      expect(ids(PlaceSort.nearStation), ['new', 'mid', 'old']);
    });

    test('保存した名前から読む。知らない名前は新しい順', () {
      expect(PlaceSort.fromName('oldest'), PlaceSort.oldest);
      expect(PlaceSort.fromName('???'), PlaceSort.newest);
      expect(PlaceSort.fromName(null), PlaceSort.newest);
    });
  });

  test('地域のシートには、ある地域だけを多い順に、件数つきで並べる。地域なしは数だけ', () {
    final groups = areaGroups([
      place('a', area: kamakura),
      place('b', area: yokohama),
      place('c', area: yokohama),
      place('d', area: shibuya),
      place('e'),
    ]);
    expect(groups.noArea, 1);
    expect(
      [for (final g in groups.groups) (g.prefecture, g.count)],
      [('神奈川県', 3), ('東京都', 1)],
    );
    expect(groups.groups.first.cities, [
      (city: '横浜市', count: 2),
      (city: '鎌倉市', count: 1),
    ]);
  });

  test('思い出は、題名と行った場所の名前で探し、新しい順・古い順に並べる', () {
    Memory memory(
      String id,
      String title,
      int day, [
      List<String> at = const [],
    ]) => Memory(
      id: id,
      title: title,
      date: DateTime(2024, 5, day),
      createdBy: 'me',
      createdAt: DateTime(2024, 5, day),
      updatedAt: DateTime(2024, 5, day),
      placeIds: at,
    );
    final memories = [
      memory('m1', '水族館デート', 1),
      memory('m2', '誕生日', 3, ['a']),
      memory('m3', '散歩', 2),
    ];
    final places = [place('a', name: '海辺のカフェ')];
    List<String> ids({String q = '', MemorySort s = MemorySort.newest}) => [
      for (final m in filterMemories(memories, places, query: q, sort: s)) m.id,
    ];
    expect(ids(), ['m2', 'm3', 'm1']);
    expect(ids(s: MemorySort.oldest), ['m1', 'm3', 'm2']);
    expect(ids(q: 'すいぞく'), isEmpty); // 漢字の読みでは探さない
    expect(ids(q: '水族館'), ['m1']);
    expect(ids(q: 'カフェ'), ['m2']);
  });
}
