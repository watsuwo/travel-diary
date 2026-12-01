// 行きたい場所と思い出の一覧で、探す・絞り込む・並べ替える (docs/DESIGN.md「04 行きたい: 探す・絞り込む・並べ替える」
// 「09 思い出の一覧: 探す・並べ替える」)。
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/data/list_settings_store.dart';
import 'package:odekake_techo/domain/list_filters.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/domain/weekend.dart';

import '../support/fakes.dart';
import 'flow_test.dart' show openTab;

Place place(
  String id,
  String name, {
  PlaceTag tag = PlaceTag.food,
  String by = 'me',
  int day = 1,
  PlaceArea? area,
  PlaceLocation? at,
}) => Place(
  id: id,
  name: name,
  tag: tag,
  addedBy: by,
  createdAt: DateTime(2024, 4, day),
  updatedAt: DateTime(2024, 4, day),
  area: area,
  location: at,
);

const kamakura = PlaceArea(prefecture: '神奈川県', city: '鎌倉市');
const yokohama = PlaceArea(prefecture: '神奈川県', city: '横浜市');
const shibuya = PlaceArea(prefecture: '東京都', city: '渋谷区');

/// 一覧に出ている場所の名前を、上から順に。
List<String> listed(WidgetTester t, List<String> names) {
  final found = [
    for (final n in names)
      if (find.text(n).evaluate().isNotEmpty)
        (n, t.getTopLeft(find.text(n)).dy),
  ]..sort((a, b) => a.$2.compareTo(b.$2));
  return [for (final (n, _) in found) n];
}

void main() {
  final places = [
    place('a', '海辺のカフェ', day: 1, area: kamakura),
    place('b', '中華街', tag: PlaceTag.sightseeing, day: 2, area: yokohama),
    place('c', 'パン屋', tag: PlaceTag.shop, by: 'you', day: 3, area: shibuya),
    place('d', '高尾山', tag: PlaceTag.nature, day: 4),
  ];
  final names = [for (final p in places) p.name];

  Future<MemoryListSettingsStore> openPlaces(
    WidgetTester t, {
    FakeWeekendService? weekend,
    MemoryListSettingsStore? settings,
  }) async {
    final store = settings ?? MemoryListSettingsStore();
    final repo = MemoryAppRepository(
      seededData(withPartner: true).copyWith(places: places),
    );
    await t.pumpWidget(
      testApp(testOverrides(repo: repo, weekend: weekend, listSettings: store)),
    );
    await t.pumpAndSettle();
    await openTab(t, '行きたい');
    return store;
  }

  testWidgets('名前・地域で探すと、合う場所だけが残り、条件と件数が出る。条件を外すと戻る', (t) async {
    await openPlaces(t);
    expect(listed(t, names), ['高尾山', 'パン屋', '中華街', '海辺のカフェ']);
    expect(find.byKey(const Key('list.filterSummary')), findsNothing);

    await t.enterText(find.byKey(const Key('list.search')), 'ﾊﾟﾝ');
    await t.pump();
    expect(listed(t, names), ['パン屋']);
    expect(find.text('「ﾊﾟﾝ」で1件'), findsOneWidget);
    expect(find.text('行っていない(1)'), findsOneWidget);

    await t.enterText(find.byKey(const Key('list.search')), '神奈川');
    await t.pump();
    expect(listed(t, names), ['中華街', '海辺のカフェ']);

    await t.tap(find.byKey(const Key('list.filterClear')));
    await t.pumpAndSettle();
    expect(listed(t, names), hasLength(4));
    expect(find.text('神奈川'), findsNothing);
  });

  testWidgets('タグはいくつでも選べ、札に選んだものが出る。シートの「外す」でそのシートの選択を空にできる', (t) async {
    await openPlaces(t);
    await t.tap(find.byKey(const Key('places.tags')));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(CheckboxListTile, 'お店'));
    await t.pump();
    await t.tap(find.widgetWithText(CheckboxListTile, '自然'));
    await t.pump();
    expect(find.text('2件を見る'), findsOneWidget);
    await t.tap(find.byKey(const Key('sheet.apply')));
    await t.pumpAndSettle();
    expect(listed(t, names), ['高尾山', 'パン屋']);
    expect(find.text('お店ほか1'), findsOneWidget);

    await t.tap(find.byKey(const Key('places.tags')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('sheet.clear')));
    await t.pump();
    expect(find.text('4件を見る'), findsOneWidget);
    await t.tap(find.byKey(const Key('sheet.apply')));
    await t.pumpAndSettle();
    expect(listed(t, names), hasLength(4));
  });

  testWidgets('地域は、ある都道府県と市区町村だけを件数つきで並べ、都道府県ごと・市区町村・地域なしで絞れる', (t) async {
    await openPlaces(t);
    await t.tap(find.byKey(const Key('places.areas')));
    await t.pumpAndSettle();
    expect(find.text('神奈川県すべて'), findsOneWidget);
    expect(find.text('東京都すべて'), findsOneWidget);
    expect(find.text('地域なし'), findsOneWidget);
    expect(find.text('大阪府すべて'), findsNothing);

    // 都道府県ごと選ぶと、その下の市区町村も選んだことになる
    await t.tap(find.widgetWithText(CheckboxListTile, '神奈川県すべて'));
    await t.pump();
    final yokohamaRow = t.widget<CheckboxListTile>(
      find.widgetWithText(CheckboxListTile, '横浜市'),
    );
    expect(yokohamaRow.value, isTrue);
    expect(yokohamaRow.onChanged, isNull);
    await t.tap(find.byKey(const Key('sheet.apply')));
    await t.pumpAndSettle();
    expect(listed(t, names), ['中華街', '海辺のカフェ']);
    expect(find.text('神奈川県'), findsOneWidget); // 札

    // 市区町村と地域なし
    await t.tap(find.byKey(const Key('places.areas')));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(CheckboxListTile, '神奈川県すべて'));
    await t.pump();
    await t.tap(find.widgetWithText(CheckboxListTile, '鎌倉市'));
    await t.pump();
    await t.tap(find.widgetWithText(CheckboxListTile, '地域なし'));
    await t.pump();
    await t.tap(find.byKey(const Key('sheet.apply')));
    await t.pumpAndSettle();
    expect(listed(t, names), ['高尾山', '海辺のカフェ']);
  });

  testWidgets('保存した人で絞れる (自分・相手の呼び名)', (t) async {
    await openPlaces(t);
    await t.tap(find.byKey(const Key('places.addedBy')));
    await t.pumpAndSettle();
    expect(find.widgetWithText(CheckboxListTile, '自分'), findsOneWidget);
    await t.tap(find.widgetWithText(CheckboxListTile, 'けんた'));
    await t.pump();
    await t.tap(find.byKey(const Key('sheet.apply')));
    await t.pumpAndSettle();
    expect(listed(t, names), ['パン屋']);
  });

  testWidgets('並べ替えは端末に覚え、開き直しても続く。駅から近い順は、出かける駅を決めたときだけ選べる', (t) async {
    final store = await openPlaces(t);
    await t.tap(find.byKey(const Key('places.sort')));
    await t.pumpAndSettle();
    expect(find.textContaining('駅から近い順'), findsNothing);
    await t.tap(find.text('古く保存した順'));
    await t.pumpAndSettle();
    expect(listed(t, names), ['海辺のカフェ', '中華街', 'パン屋', '高尾山']);
    expect(store.placeSort, PlaceSort.oldest);
    // 札は短い名前 (シートでは「古く保存した順」)
    expect(
      find.descendant(
        of: find.byKey(const Key('places.sort')),
        matching: find.text('古い順'),
      ),
      findsOneWidget,
    );

    // 出かける駅 (清澄白河) を決めたペア。開き直しても古い順のまま
    await openPlaces(
      t,
      settings: store,
      weekend: FakeWeekendService(
        state: const WeekendState(
          settings: WeekendSettings(
            active: true,
            stationId: 'kiyosumi',
            stationName: '清澄白河',
            stationLocation: PlaceLocation(35.6823, 139.7985),
          ),
        ),
      ),
    );
    expect(listed(t, names), ['海辺のカフェ', '中華街', 'パン屋', '高尾山']);
    await t.tap(find.byKey(const Key('places.sort')));
    await t.pumpAndSettle();
    await t.tap(find.text('清澄白河駅から近い順'));
    await t.pumpAndSettle();
    // 位置のない場所は最後 (この見本は位置がないので、新しい順のまま)
    expect(listed(t, names), ['高尾山', 'パン屋', '中華街', '海辺のカフェ']);
    expect(store.placeSort, PlaceSort.nearStation);
  });

  testWidgets('思い出は、題名と行った場所の名前で探せ、古い順にも並べられる', (t) async {
    Memory memory(
      String id,
      String title,
      int day, [
      List<String> at = const [],
    ]) => Memory(
      id: id,
      title: title,
      date: DateTime(2024, 4, day),
      createdBy: 'me',
      createdAt: DateTime(2024, 4, day),
      updatedAt: DateTime(2024, 4, day),
      placeIds: at,
    );
    final repo = MemoryAppRepository(
      seededData(withPartner: true).copyWith(
        places: places,
        memories: [
          memory('m1', '水族館デート', 1),
          memory('m2', '誕生日', 3, ['a']),
          memory('m3', '散歩', 2),
        ],
      ),
    );
    final store = MemoryListSettingsStore();
    await t.pumpWidget(testApp(testOverrides(repo: repo, listSettings: store)));
    await t.pumpAndSettle();
    await openTab(t, '思い出');
    final titles = ['水族館デート', '誕生日', '散歩'];
    expect(listed(t, titles), ['誕生日', '散歩', '水族館デート']);

    await t.enterText(find.byKey(const Key('list.search')), 'カフェ');
    await t.pump();
    expect(listed(t, titles), ['誕生日']);
    await t.enterText(find.byKey(const Key('list.search')), '温泉');
    await t.pump();
    expect(find.text('条件に合う思い出がありません。'), findsOneWidget);
    await t.tap(find.byKey(const Key('list.filterClear')));
    await t.pumpAndSettle();

    await t.tap(find.byKey(const Key('memories.sort')));
    await t.pumpAndSettle();
    await t.tap(find.text('古い順'));
    await t.pumpAndSettle();
    expect(listed(t, titles), ['水族館デート', '散歩', '誕生日']);
    expect(store.memorySort, MemorySort.oldest);
  });
}
