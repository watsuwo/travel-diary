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
    List<Memory> memories = const [],
  }) async {
    final store = settings ?? MemoryListSettingsStore();
    final repo = MemoryAppRepository(
      seededData(withPartner: true)
          .copyWith(places: places, memories: memories),
    );
    await t.pumpWidget(
      testApp(testOverrides(repo: repo, weekend: weekend, listSettings: store)),
    );
    await t.pumpAndSettle();
    await openTab(t, '行きたい');
    return store;
  }

  /// 切り替えの札 [key] に、数 [count] が添えてあること。
  void expectTab(WidgetTester t, String key, int count) => expect(
    find.descendant(of: find.byKey(Key(key)), matching: find.text('$count')),
    findsOneWidget,
  );

  Future<void> openFilters(WidgetTester t) async {
    await t.tap(find.byKey(const Key('places.filters')));
    await t.pumpAndSettle();
  }

  Future<void> apply(WidgetTester t) async {
    await t.tap(find.byKey(const Key('sheet.apply')));
    await t.pumpAndSettle();
  }

  Future<void> tapVisible(WidgetTester t, Finder finder) async {
    await t.ensureVisible(finder);
    await t.tap(finder);
    await t.pumpAndSettle();
  }

  testWidgets('検索は行った場所にも届き、文字を消すと元の一覧に戻る', (t) async {
    await openPlaces(
      t,
      memories: [
        Memory(
          id: 'm',
          title: '海へ',
          date: fixedToday,
          createdAt: fixedToday,
          updatedAt: fixedToday,
          createdBy: 'me',
          placeIds: const ['a'],
        ),
      ],
    );
    expect(listed(t, names), ['高尾山', 'パン屋', '中華街']);
    final search = find.byKey(const Key('list.search'));
    await t.enterText(search, 'ﾊﾟﾝ');
    await t.pump();
    expect(listed(t, names), ['パン屋']);
    await t.enterText(search, '神奈川');
    await t.pump();
    expect(listed(t, names), ['中華街', '海辺のカフェ']);
    // 文字を入れると「すべて」から探す。数は検索に合うものだけ
    expectTab(t, 'places.filter.all', 2);
    // そこから「行った」に絞れる (海辺のカフェは行った場所)
    await t.tap(find.byKey(const Key('places.filter.visited')));
    await t.pumpAndSettle();
    expect(listed(t, names), ['海辺のカフェ']);
    await t.tap(find.byKey(const Key('places.filter.todo')));
    await t.pumpAndSettle();
    expect(listed(t, names), ['中華街']);
    // 文字を消すと、はじめの「行きたい」に戻る
    await t.tap(find.byKey(const Key('list.search.clear')));
    await t.pumpAndSettle();
    expect(listed(t, names), ['高尾山', 'パン屋', '中華街']);
    await openFilters(t);
    expect(find.text('3件を見る'), findsOneWidget);
  });

  testWidgets('タグの名前でも探せる。名前や地域の言葉と組み合わせられる', (t) async {
    await openPlaces(t);
    final search = find.byKey(const Key('list.search'));
    await t.enterText(search, '観光');
    await t.pump();
    expect(listed(t, names), ['中華街']);
    await t.enterText(search, '神奈川 ご飯');
    await t.pump();
    expect(listed(t, names), ['海辺のカフェ']);
  });

  testWidgets('タグ・保存した人を一緒に選び、検索語と絞り込みを別々に解除できる', (t) async {
    await openPlaces(t);
    await openFilters(t);
    for (final label in ['お店', '自然', 'けんた']) {
      await tapVisible(t, find.widgetWithText(FilterChip, label));
    }
    expect(find.text('1件を見る'), findsOneWidget);
    await apply(t);
    expect(listed(t, names), ['パン屋']);
    expect(find.byType(InputChip), findsNWidgets(3));
    final search = find.byKey(const Key('list.search'));
    await t.enterText(search, '神奈川');
    await t.pump();
    expect(find.text('条件に合う場所がありません。'), findsOneWidget);
    await t.tap(find.byKey(const Key('list.search.clear')));
    await t.pumpAndSettle();
    expect(listed(t, names), ['パン屋']);
    await t.enterText(search, '神奈川');
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('list.filterClear')));
    await t.pumpAndSettle();
    expect(t.widget<TextField>(search).controller!.text, '神奈川');
    expect(listed(t, names), ['中華街', '海辺のカフェ']);
  });

  testWidgets('かけている条件の札の「×」は、何を外すかを読み上げ、その条件だけを外す', (t) async {
    await openPlaces(t);
    await openFilters(t);
    for (final label in ['お店', '自然']) {
      await tapVisible(t, find.widgetWithText(FilterChip, label));
    }
    await apply(t);
    expect(listed(t, names), ['高尾山', 'パン屋']);
    // 既定の「削除」では、場所を消すように聞こえる
    expect(find.byTooltip('削除'), findsNothing);
    expect(find.byTooltip('お店を外す'), findsOneWidget);
    await t.tap(find.byTooltip('お店を外す'));
    await t.pumpAndSettle();
    expect(find.byType(InputChip), findsOneWidget);
    expect(listed(t, names), ['高尾山']);
  });

  testWidgets('地域は都道府県ごと・市区町村・地域が未設定の場所で絞れる', (t) async {
    await openPlaces(t);
    await openFilters(t);
    await tapVisible(t, find.widgetWithText(ExpansionTile, '神奈川県'));
    final whole = find.widgetWithText(CheckboxListTile, '神奈川県');
    await tapVisible(t, whole);
    final yokohamaRow = t.widget<CheckboxListTile>(
      find.widgetWithText(CheckboxListTile, '横浜市'),
    );
    expect(yokohamaRow.value, isTrue);
    expect(yokohamaRow.onChanged, isNull);
    await apply(t);
    expect(listed(t, names), ['中華街', '海辺のカフェ']);
    expect(find.widgetWithText(InputChip, '神奈川県'), findsOneWidget);
    await openFilters(t);
    await tapVisible(t, whole);
    await tapVisible(t, find.widgetWithText(CheckboxListTile, '鎌倉市'));
    await tapVisible(t, find.widgetWithText(CheckboxListTile, '地域が未設定の場所'));
    await apply(t);
    expect(listed(t, names), ['高尾山', '海辺のカフェ']);
  });

  testWidgets('絞り込みは候補の高さで開き、市区町村が多いときは適用ボタンを残してスクロールできる', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 844);
    addTearDown(t.view.reset);
    final towns = [
      for (var i = 1; i <= 25; i++)
        place(
          'p$i',
          '喫茶店$i',
          area: PlaceArea(
            prefecture: '神奈川県',
            city: '市${i.toString().padLeft(2, '0')}',
          ),
        ),
    ];
    final repo = MemoryAppRepository(seededData().copyWith(places: towns));
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    await openTab(t, '行きたい');
    await openFilters(t);

    final prefecture = find.widgetWithText(ExpansionTile, '神奈川県');
    final button = find.byKey(const Key('sheet.apply'));
    // 候補が収まるとき、適用ボタンは最終行のすぐ下にある。
    final gap = t.getTopLeft(button).dy - t.getBottomLeft(prefecture).dy;
    expect(gap, inInclusiveRange(0, 48));
    await t.tap(prefecture);
    await t.pumpAndSettle();
    final footer = t.getCenter(button);
    expect(button.hitTestable(), findsOneWidget);
    final last = find.widgetWithText(CheckboxListTile, '市25');
    final options = find.descendant(
      of: find.byType(BottomSheet),
      matching: find.byType(ListView),
    );
    await t.dragUntilVisible(
      last.hitTestable(),
      options,
      const Offset(0, -300),
    );
    await t.pumpAndSettle();
    await t.tap(last);
    await t.pumpAndSettle();
    expect(t.getCenter(button), footer);
    expect(find.text('1件を見る'), findsOneWidget);
    await apply(t);
    expect(find.text('喫茶店25'), findsOneWidget);
    expect(find.text('喫茶店1'), findsNothing);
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
    expect(
      t
          .widget<ActionChip>(
            find.descendant(
              of: find.byKey(const Key('places.sort')),
              matching: find.byType(ActionChip),
            ),
          )
          .tooltip,
      contains('古い順'),
    );

    // 今の並びが札の文字に出る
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
    expect(find.textContaining('海辺のカフェ'), findsOneWidget);
    await t.enterText(find.byKey(const Key('list.search')), '温泉');
    await t.pump();
    expect(find.text('条件に合う思い出がありません。'), findsOneWidget);
    await t.tap(find.byKey(const Key('list.search.clear')));
    await t.pumpAndSettle();

    await t.tap(find.byKey(const Key('memories.sort')));
    await t.pumpAndSettle();
    await t.tap(find.text('古い順'));
    await t.pumpAndSettle();
    expect(listed(t, titles), ['水族館デート', '散歩', '誕生日']);
    expect(store.memorySort, MemorySort.oldest);
  });

  testWidgets('「絞り込み」の条件の数の印は、ボタンの文字にかぶらない', (t) async {
    await openPlaces(t);
    await openFilters(t);
    for (final label in ['お店', '自然']) {
      await tapVisible(t, find.widgetWithText(FilterChip, label));
    }
    await apply(t);
    final button = find.byKey(const Key('places.filters'));
    final count = t.getRect(
      find.descendant(of: button, matching: find.text('2')),
    );
    final label = t.getRect(
      find.descendant(of: button, matching: find.text('絞り込み')),
    );
    // 数の文字のまわりの丸 (左右に 4 の余白) まで含めて比べる
    expect(count.inflate(4).overlaps(label), isFalse);
  });
}
