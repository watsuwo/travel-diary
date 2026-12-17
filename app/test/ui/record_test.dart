// おでかけの記録 (docs/DESIGN.md の「09 おでかけの記録」)。
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/ui/memory_detail_screen.dart';
import 'package:odekake_techo/ui/record_screen.dart';

import '../support/fakes.dart';
import 'flow_test.dart' show openTab;

Place place(String id, {String? pref, String city = '', PlaceTag? tag}) =>
    Place(
      id: id,
      name: id,
      tag: tag,
      addedBy: 'me',
      createdAt: DateTime(2025),
      updatedAt: DateTime(2025),
      area: pref == null ? null : PlaceArea(prefecture: pref, city: city),
    );

Memory memory(
  String id,
  DateTime date, {
  List<String> placeIds = const [],
  List<String> photos = const [],
}) => Memory(
  id: id,
  title: id,
  date: date,
  createdBy: 'me',
  createdAt: DateTime(2025),
  updatedAt: DateTime(2025),
  placeIds: placeIds,
  photos: photos,
);

final places = [
  place('shibuya', pref: '東京都', city: '渋谷区', tag: PlaceTag.food),
  place('kamakura', pref: '神奈川県', city: '鎌倉市', tag: PlaceTag.nature),
  place('kyoto', pref: '京都府', city: '京都市', tag: PlaceTag.trip),
];

final memories = [
  memory('鎌倉の海', DateTime(2025, 6, 1), placeIds: ['kamakura']),
  memory(
    '渋谷でご飯',
    DateTime(2026, 3, 8),
    placeIds: ['shibuya'],
    photos: ['a.jpg', 'b.jpg'],
  ),
  memory('京都旅行', DateTime(2026, 11, 3), placeIds: ['kyoto', 'kamakura']),
];

final plans = [
  // 過ぎた予定は、思い出がなくても数える
  Plan(
    id: 'p',
    title: '鎌倉また',
    date: DateTime(2026, 3, 20),
    createdBy: 'me',
    createdAt: DateTime(2025),
    updatedAt: DateTime(2025),
    placeIds: const ['kamakura'],
  ),
];

void main() {
  Future<void> open(WidgetTester t, {DateTime? now, List<Memory>? list}) async {
    t.view.physicalSize = const Size(390, 844) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      testApp(
        testOverrides(
          now: now ?? DateTime(2026, 12, 1),
          repo: MemoryAppRepository(
            seededData(withPartner: true).copyWith(
              places: places,
              memories: list ?? memories,
              plans: plans,
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> openRecord(WidgetTester t) async {
    await openTab(t, '思い出');
    await t.tap(find.byKey(const Key('memories.record')));
    await t.pumpAndSettle();
  }

  testWidgets('思い出のタブの上から、これまでの記録を開く。思い出と過ぎた予定を数え、都道府県と市区町村を出す', (t) async {
    await open(t);
    await openTab(t, '思い出');
    expect(find.text('都道府県3・市区町村3'), findsOneWidget);
    await t.tap(find.byKey(const Key('memories.record')));
    await t.pumpAndSettle();
    expect(find.byType(RecordScreen), findsOneWidget);
    final handle = t.ensureSemantics();
    expect(
      t.getSemantics(find.byKey(const Key('record.stat.outings'))).label,
      'おでかけ 4',
    );
    expect(
      t.getSemantics(find.byKey(const Key('record.stat.photos'))).label,
      '写真 2',
    );
    expect(
      t.getSemantics(find.byKey(const Key('record.map'))).label,
      '47都道府県のうち3に行きました',
    );
    handle.dispose();
    expect(find.text('3 / 47'), findsOneWidget);
    expect(find.text('東京都'), findsOneWidget);
    expect(find.text('渋谷区'), findsOneWidget);
    // これまでのすべてには、月ごとの数を出さない
    expect(find.byKey(const Key('record.month.1')), findsNothing);
  });

  testWidgets('年を選ぶと、その年の月ごとの数と、はじめて行った都道府県を出す', (t) async {
    await open(t);
    await openRecord(t);
    await t.tap(find.byKey(const Key('record.year.2026')));
    await t.pumpAndSettle();
    final handle = t.ensureSemantics();
    expect(
      t.getSemantics(find.byKey(const Key('record.stat.outings'))).label,
      'おでかけ 3',
    );
    final list = find
        .descendant(
          of: find.byKey(const Key('record.list')),
          matching: find.byType(Scrollable),
        )
        .first;
    // 神奈川県は 2025 年に行っているので「はじめて」は東京都と京都府だけ
    await t.scrollUntilVisible(find.text('京都府'), 200, scrollable: list);
    expect(find.text('2026年にはじめて'), findsOneWidget);
    expect(find.text('はじめて'), findsNWidgets(2));
    await t.scrollUntilVisible(
      find.byKey(const Key('record.month.12')),
      200,
      scrollable: list,
    );
    expect(
      t.getSemantics(find.byKey(const Key('record.month.3'))).label,
      '3月 2回',
    );
    handle.dispose();
    await t.scrollUntilVisible(
      find.byKey(const Key('record.mostPhotos')),
      200,
      scrollable: list,
    );
    await t.tap(find.byKey(const Key('record.mostPhotos')));
    await t.pumpAndSettle();
    expect(find.byType(MemoryDetailScreen), findsOneWidget);
  });

  testWidgets('思い出のタブで年を絞っていると、その年の記録を開く', (t) async {
    await open(t);
    await openTab(t, '思い出');
    await t.tap(find.byKey(const Key('memories.years')));
    await t.pumpAndSettle();
    await t.tap(find.text('2025年').last);
    await t.pumpAndSettle();
    expect(find.text('2025年の記録'), findsOneWidget);
    expect(find.text('おでかけ1回・都道府県1'), findsOneWidget);
  });

  testWidgets('思い出の場所に地域がなくても、過ぎた予定の場所の地域を数える', (t) async {
    await open(t, list: [memory('家', DateTime(2026, 1, 1))]);
    await openRecord(t);
    // 過ぎた予定の場所 (鎌倉) は地域がある
    expect(find.text('神奈川県'), findsOneWidget);
    expect(find.byKey(const Key('record.areas.empty')), findsNothing);
  });

  testWidgets('ホームでは、12 月 15 日から 1 月まで、その年の記録を出す', (t) async {
    await open(t, now: DateTime(2026, 12, 14));
    expect(find.byKey(const Key('home.yearRecord')), findsNothing);
    await open(t, now: DateTime(2026, 12, 20));
    await t.scrollUntilVisible(
      find.byKey(const Key('home.yearRecord')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('2026年の記録'), findsOneWidget);
    expect(find.text('おでかけ3回・都道府県3'), findsOneWidget);
    await t.tap(find.byKey(const Key('home.yearRecord')));
    await t.pumpAndSettle();
    expect(find.byType(RecordScreen), findsOneWidget);
    expect(
      t.widget<ChoiceChip>(find.byKey(const Key('record.year.2026'))).selected,
      isTrue,
    );
  });
}
