// おでかけの記録 (docs/DESIGN.md の「09 おでかけの記録」)。
import 'dart:ui' show Tristate;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/ui/memory_detail_screen.dart';
import 'package:odekake_techo/ui/record_tab.dart';

import '../support/fakes.dart';
import 'flow_test.dart' show openTab;

Place place(
  String id, {
  String? pref,
  String city = '',
  PlaceTag? tag,
  PlaceLocation? at,
}) => Place(
  id: id,
  name: id,
  tag: tag,
  addedBy: 'me',
  createdAt: DateTime(2025),
  updatedAt: DateTime(2025),
  area: pref == null ? null : PlaceArea(prefecture: pref, city: city),
  location: at,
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

// 京都は位置を決めていない (地図にはピンを立てられない)
final places = [
  place(
    'shibuya',
    pref: '東京都',
    city: '渋谷区',
    tag: PlaceTag.food,
    at: const PlaceLocation(35.66, 139.70),
  ),
  place(
    'kamakura',
    pref: '神奈川県',
    city: '鎌倉市',
    tag: PlaceTag.nature,
    at: const PlaceLocation(35.32, 139.55),
  ),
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
  Future<void> open(
    WidgetTester t, {
    DateTime? now,
    List<Memory>? list,
    Locale locale = const Locale('ja'),
    Size size = const Size(390, 844),
  }) async {
    t.view.physicalSize = size * 3;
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
        locale: locale,
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> openRecord(WidgetTester t) => openTab(t, '記録');

  testWidgets('下のタブの「記録」で、これまでの記録を出す。思い出と過ぎた予定を数え、都道府県と市区町村を出す', (t) async {
    await open(t);
    await openRecord(t);
    expect(find.byType(RecordTab), findsOneWidget);
    // アルバム (思い出) のタイムラインには、記録の入口を置かない
    await openTab(t, 'アルバム');
    expect(find.byKey(const Key('memories.record')), findsNothing);
    await openRecord(t);
    final handle = t.ensureSemantics();
    expect(
      t.getSemantics(find.byKey(const Key('record.stat.outings'))).label,
      'おでかけ 4',
    );
    expect(
      t.getSemantics(find.byKey(const Key('record.stat.photos'))).label,
      '写真 2',
    );
    expect(find.bySemanticsLabel('47都道府県のうち3に行きました'), findsOneWidget);
    // 地図には位置の決まった場所 (渋谷・鎌倉) のピンを立て、京都は数だけ書く
    expect(
      t.getSemantics(find.byKey(const Key('record.map'))).label,
      '行った場所の地図。2か所。押すと広げます',
    );
    handle.dispose();
    expect(
      t.widget<Text>(find.byKey(const Key('record.prefectureCount'))).data,
      '3',
    );
    expect(find.text('pin:shibuya'), findsOneWidget);
    expect(find.text('pin:kamakura'), findsOneWidget);
    expect(find.text('pin:kyoto'), findsNothing);
    expect(find.text('位置の決まっていない1か所は、地図に出ていません。'), findsOneWidget);
    expect(find.text('東京都'), findsOneWidget);
    expect(find.text('渋谷区'), findsOneWidget);
    // これまでのおでかけは新しい順で、年が変わるところに年を書く
    await t.scrollUntilVisible(
      find.byKey(const Key('record.outing.鎌倉の海')),
      200,
      scrollable: find
          .descendant(
            of: find.byKey(const Key('record.list')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('これまでのおでかけ'), findsOneWidget);
    expect(find.text('2025'), findsOneWidget);
  });

  testWidgets('年を選ぶと、その年の数と、はじめて行った都道府県と、その年のおでかけを出す', (t) async {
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
    expect(find.text('はじめて'), findsNWidgets(2));
    handle.dispose();
    // 下に、その年のおでかけをすべて新しい順で出す (2025 年の鎌倉の海は出さない)
    await t.scrollUntilVisible(
      find.byKey(const Key('record.outing.渋谷でご飯')),
      200,
      scrollable: list,
    );
    expect(find.text('2026年のおでかけ'), findsOneWidget);
    final rows = find.byWidgetPredicate(
      (w) => '${w.key}'.contains('record.outing.'),
    );
    expect(
      [for (final e in rows.evaluate()) '${e.widget.key}'],
      [
        "[<'record.outing.京都旅行'>]",
        "[<'record.outing.p'>]",
        "[<'record.outing.渋谷でご飯'>]",
      ],
    );
    expect(find.byKey(const Key('record.outing.鎌倉の海')), findsNothing);
    await t.tap(find.byKey(const Key('record.outing.渋谷でご飯')));
    await t.pumpAndSettle();
    expect(find.byType(MemoryDetailScreen), findsOneWidget);
  });

  testWidgets('地図を押すと全画面の地図を開き、ピンからその場所のおでかけを開く', (t) async {
    await open(t);
    await openRecord(t);
    await t.tap(find.byKey(const Key('record.map')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('recordMap.screen')), findsOneWidget);
    expect(find.text('行った場所'), findsOneWidget);
    // 何回も行った場所 (鎌倉は 3 回) は、おでかけの一覧を新しい順で出す
    await t.tap(find.byKey(const Key('map.pin.kamakura')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('recordMap.sheet')), findsOneWidget);
    expect(find.text('3回'), findsOneWidget);
    final rows = find.descendant(
      of: find.byKey(const Key('recordMap.sheet')),
      matching: find.byWidgetPredicate(
        (w) => '${w.key}'.contains('record.outing.'),
      ),
    );
    expect(
      [for (final e in rows.evaluate()) '${e.widget.key}'],
      [
        "[<'record.outing.京都旅行'>]",
        "[<'record.outing.p'>]",
        "[<'record.outing.鎌倉の海'>]",
      ],
    );
    await t.tap(find.byKey(const Key('record.outing.鎌倉の海')));
    await t.pumpAndSettle();
    expect(find.byType(MemoryDetailScreen), findsOneWidget);
    Navigator.of(t.element(find.byType(MemoryDetailScreen))).pop();
    await t.pumpAndSettle();
    Navigator.of(t.element(find.byKey(const Key('recordMap.sheet')))).pop();
    await t.pumpAndSettle();
    // 1 回だけ行った場所は、そのおでかけをすぐ開く
    await t.tap(find.byKey(const Key('map.pin.shibuya')));
    await t.pumpAndSettle();
    expect(find.byType(MemoryDetailScreen), findsOneWidget);
  });

  testWidgets('年を選んでいると、地図もその年に行った場所だけにする', (t) async {
    await open(t);
    await openRecord(t);
    await t.tap(find.byKey(const Key('record.year.2025')));
    await t.pumpAndSettle();
    expect(find.text('pin:kamakura'), findsOneWidget);
    expect(find.text('pin:shibuya'), findsNothing);
    expect(find.byKey(const Key('record.map.unplaced')), findsNothing);
    await t.tap(find.byKey(const Key('record.map')));
    await t.pumpAndSettle();
    expect(find.text('2025年に行った場所'), findsOneWidget);
    await t.tap(find.byKey(const Key('map.pin.kamakura')));
    await t.pumpAndSettle();
    expect(find.byType(MemoryDetailScreen), findsOneWidget);
  });

  testWidgets('位置の決まった場所がなければ、地図の代わりに決め方を書く', (t) async {
    await open(
      t,
      list: [
        memory('京都旅行', DateTime(2025, 11, 3), placeIds: ['kyoto']),
      ],
    );
    await openRecord(t);
    // 2025 年に行ったのは、位置を決めていない京都だけ
    await t.tap(find.byKey(const Key('record.year.2025')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('record.map')), findsNothing);
    expect(find.byKey(const Key('record.map.empty')), findsOneWidget);
    // これまででは、過ぎた予定の鎌倉にピンを立てる
    await t.tap(find.byKey(const Key('record.year.all')));
    await t.pumpAndSettle();
    expect(find.text('pin:kamakura'), findsOneWidget);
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
    final semantics = t.ensureSemantics();
    await t.tap(find.byKey(const Key('home.yearRecord')));
    await t.pumpAndSettle();
    // 記録のタブにして、その年を出す
    expect(
      t.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      4,
    );
    expect(find.byType(RecordTab), findsOneWidget);
    expect(
      t
          .getSemantics(find.byKey(const Key('record.year.2026')))
          .flagsCollection
          .isSelected,
      Tristate.isTrue,
    );
    semantics.dispose();
  });
  // 年の索引・3 つの数・おでかけの行が、小さい幅と文字拡大でも読めて押せることを確かめる。
  for (final locale in const [Locale('ja'), Locale('en')]) {
    for (final scale in [1.3, 2.0]) {
      for (final dark in [false, true]) {
        testWidgets('320dp / ${locale.languageCode} / $scale 倍 / dark=$dark', (
          t,
        ) async {
          t.platformDispatcher.textScaleFactorTestValue = scale;
          t.platformDispatcher.platformBrightnessTestValue = dark
              ? Brightness.dark
              : Brightness.light;
          t.platformDispatcher.accessibilityFeaturesTestValue =
              const FakeAccessibilityFeatures(disableAnimations: true);
          addTearDown(t.platformDispatcher.clearAllTestValues);
          await open(t, locale: locale, size: const Size(320, 844));
          await openTab(t, locale.languageCode == 'en' ? 'Record' : '記録');
          final year = find.byKey(const Key('record.year.2026'));
          await t.ensureVisible(year);
          expect(t.getSize(year).height, greaterThanOrEqualTo(48));
          await t.tap(year);
          await t.pumpAndSettle();
          final semantics = t.ensureSemantics();
          try {
            expect(
              t.getSemantics(year).flagsCollection.isSelected,
              Tristate.isTrue,
            );
            final list = find
                .descendant(
                  of: find.byKey(const Key('record.list')),
                  matching: find.byType(Scrollable),
                )
                .first;
            final outings = find.byKey(const Key('record.stat.outings'));
            await t.scrollUntilVisible(outings, 200, scrollable: list);
            expect(
              t.getSemantics(outings).label,
              locale.languageCode == 'ja' ? 'おでかけ 3' : 'Outings: 3',
            );
            final last = find.byKey(const Key('record.outing.渋谷でご飯'));
            await t.scrollUntilVisible(last, 200, scrollable: list);
            expect(t.getSize(last).height, greaterThanOrEqualTo(48));
            expect(t.takeException(), isNull);
          } finally {
            semantics.dispose();
          }
        });
      }
    }
  }
  for (final size in [const Size(844, 390), const Size(768, 1024)]) {
    testWidgets('$size / 2倍で地図からおでかけの行まで表示できる', (t) async {
      t.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await open(t, size: size);
      await openRecord(t);
      await t.tap(find.byKey(const Key('record.year.2026')));
      await t.pumpAndSettle();
      final list = find
          .descendant(
            of: find.byKey(const Key('record.list')),
            matching: find.byType(Scrollable),
          )
          .first;
      await t.scrollUntilVisible(
        find.byKey(const Key('record.outing.渋谷でご飯')),
        200,
        scrollable: list,
      );
      expect(t.takeException(), isNull);
    });
  }
}
