// 文字を大きくしたとき (端末の設定で 2 倍)、読めなくなる・切れる表示がないこと。
// 撮って確かめた崩れ (2026-12-03、app/build/gallery-a11y-200) を、ここで繰り返さないようにする。
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/domain/events.dart';
import 'package:odekake_techo/ui/place_row.dart';
import 'package:odekake_techo/ui/app_mark.dart';
import 'package:odekake_techo/ui/ticket.dart';

import '../support/fakes.dart';
import 'flow_test.dart' show openTab;

AppData data() => seededData(withPartner: true).copyWith(
  places: [
    Place(
      id: 'hakone',
      name: '箱根の温泉宿',
      tag: PlaceTag.trip,
      addedBy: 'you',
      area: const PlaceArea(prefecture: '神奈川県', city: '足柄下郡箱根町'),
      createdAt: DateTime(2024, 4, 1),
      updatedAt: DateTime(2024, 4, 1),
    ),
  ],
  plans: [
    Plan(
      id: 'p1',
      title: '箱根',
      date: DateTime(2024, 5, 18),
      createdBy: 'me',
      createdAt: DateTime(2024),
      updatedAt: DateTime(2024),
      placeIds: const ['hakone'],
    ),
  ],
);

Future<void> pumpLarge(WidgetTester t) async {
  t.platformDispatcher.textScaleFactorTestValue = 2;
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  await t.pumpWidget(testApp(testOverrides(repo: MemoryAppRepository(data()))));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('ホーム以外の4タブで見出しの左端と高さ、ふたりの右端を揃え、タブの印を出す', (t) async {
    t.view.physicalSize = const Size(390, 844) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    t.view.padding = const FakeViewPadding(top: 150);
    final day = DateTime(2024, 3, 1);
    final populated = data().copyWith(
      memories: [
        Memory(
          id: 'm',
          title: '海辺',
          date: day,
          createdBy: 'me',
          createdAt: day,
          updatedAt: day,
        ),
      ],
    );
    await t.pumpWidget(
      testApp(testOverrides(repo: MemoryAppRepository(populated))),
    );
    await t.pumpAndSettle();
    final heading = find.byType(TabHeading);
    final title = find.descendant(of: heading, matching: find.byType(Text));
    final pair = find.descendant(
      of: heading,
      matching: find.byType(WalkingPair),
    );
    await openTab(t, 'カレンダー');
    final start = t.getTopLeft(title);
    // 左にタブの印 (27) と間 (10) を置く
    expect(start.dx, 20 + 27 + 10);
    expect(
      find.descendant(of: heading, matching: find.byType(Icon)),
      findsOneWidget,
    );
    final pairTop = t.getTopRight(pair);
    expect(pairTop.dx, 370);
    for (final label in ['行きたい', 'アルバム', '記録', '設定']) {
      await openTab(t, label);
      expect(t.getTopLeft(title), start, reason: label);
      expect(t.getTopRight(pair), pairTop, reason: label);
    }
  });

  testWidgets('縦長画面の見出しと文字拡大。日付は一度だけ表示し、タブ移動と回転でも操作できる', (t) async {
    t.view.physicalSize = const Size(390, 844) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    // 5月1日は記念日が先に出るので、翌日の表示を確認する。
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpWidget(
      testApp(
        testOverrides(
          repo: MemoryAppRepository(data()),
          now: DateTime(2024, 5, 2),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byType(WavePanel), findsOneWidget);
    expect(find.byType(TicketDate), findsOneWidget);
    expect(t.widget<TicketDate>(find.byType(TicketDate)).highlight, isTrue);
    for (final label in ['カレンダー', '行きたい', 'アルバム', '記録', '設定', 'ホーム']) {
      await openTab(t, label);
      expect(find.byType(WavePanel), findsOneWidget);
      expect(t.takeException(), isNull);
    }
    t.view.physicalSize = const Size(844, 390) * 3;
    await t.pumpAndSettle();
    expect(find.byType(WavePanel), findsNothing);
    expect(t.widget<TicketDate>(find.byType(TicketDate)).highlight, isFalse);
    expect(
      find.byKey(const Key('home.nextPlan')).hitTestable(),
      findsOneWidget,
    );
  });

  // タブは 6 つ。小さい画面や英語でも、ラベルを縮めて 1 行に収める
  for (final (width, locale) in const [
    (320.0, Locale('ja')),
    (390.0, Locale('ja')),
    (320.0, Locale('en')),
    (390.0, Locale('en')),
  ]) {
    testWidgets(
      '下のタブのラベルは 1 行のまま (「カレンダ / ー」と折れない) / $width / ${locale.languageCode}',
      (t) async {
        t.view.physicalSize = Size(width, 700) * 3;
        t.view.devicePixelRatio = 3;
        addTearDown(t.view.reset);
        t.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        await t.pumpWidget(
          testApp(
            testOverrides(repo: MemoryAppRepository(data())),
            locale: locale,
          ),
        );
        await t.pumpAndSettle();
        final bar = find.byType(NavigationBar);
        final labels = locale.languageCode == 'ja'
            ? ['ホーム', 'カレンダー', '行きたい', 'アルバム', '記録', '設定']
            : ['Home', 'Calendar', 'Places', 'Album', 'Record', 'Settings'];
        final heights = {
          for (final label in labels)
            t
                .getSize(find.descendant(of: bar, matching: find.text(label)))
                .height,
        };
        expect(heights, hasLength(1), reason: '$labels');
        expect(t.takeException(), isNull);
      },
    );
  }

  testWidgets('行きたいの切り替えは 3 つとも画面の中に見え、並べ替えは次の行に回る', (t) async {
    await pumpLarge(t);
    await openTab(t, '行きたい');
    final width = t.view.physicalSize.width / t.view.devicePixelRatio;
    for (final key in [
      'places.filter.todo',
      'places.filter.visited',
      'places.filter.all',
    ]) {
      expect(t.getRect(find.byKey(Key(key))).right, lessThanOrEqualTo(width));
    }
    expect(
      t.getTopLeft(find.byKey(const Key('places.sort'))).dy,
      greaterThanOrEqualTo(
        t.getBottomLeft(find.byKey(const Key('places.filter.todo'))).dy,
      ),
    );
    expect(t.takeException(), isNull);
  });

  testWidgets('行きたい場所の名前と補足は、1 行で切らずに折り返す', (t) async {
    await pumpLarge(t);
    await openTab(t, '行きたい');
    final texts = t.widgetList<Text>(
      find.descendant(
        of: find.byType(PlaceRow).first,
        matching: find.byType(Text),
      ),
    );
    expect(texts, isNotEmpty);
    for (final text in texts) {
      expect(text.maxLines ?? 2, greaterThan(1), reason: text.data);
    }
    expect(t.takeException(), isNull);
  });

  group('ホーム', () {
    Plan plan(String id, String title, DateTime date, [String? time]) => Plan(
      id: id,
      title: title,
      date: date,
      startTime: time,
      createdBy: 'me',
      createdAt: DateTime(2024),
      updatedAt: DateTime(2024),
    );

    /// 小さい画面 (iPhone SE くらい) で文字を 2 倍にして、いちばん上に [top] が出ていること。
    /// そのあとホームを下まで送り、どこもはみ出さないこと。
    Future<void> scrollThrough(WidgetTester t, AppData data, String top) async {
      t.view.physicalSize = const Size(375, 667) * 3;
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      t.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final repo = MemoryAppRepository(withEventRegion(data, 'tokyo'));
      await t.pumpWidget(
        testApp(
          testOverrides(
            repo: repo,
            // 長い名前のイベント (ホームのイベントの節も、はみ出さないこと)
            events: FakeEventService(
              repo: repo,
              feeds: {
                'tokyo': tokyoFeed([
                  testEvent(
                    'long',
                    title: '紙と光 — 和紙と照明でたどる、日本の灯りの百年',
                    addedOn: DateTime(2024, 5, 1),
                  ),
                  testEvent('short', genre: EventGenre.music),
                ]),
              },
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(find.byKey(Key(top)), findsOneWidget);
      // 下まで送る (送った先で作る行も、はみ出さないこと)
      for (var i = 0; i < 20; i++) {
        await t.drag(find.byType(Scrollable).first, const Offset(0, -300));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      }
    }

    testWidgets('次のおでかけ・イベント・これから・やることは、はみ出さない', (t) async {
      await scrollThrough(
        t,
        data().copyWith(
          plans: [
            plan('a', '鎌倉の大仏と長谷寺と江ノ島の水族館', DateTime(2024, 5, 12), '10:00'),
            plan('b', '箱根の温泉宿で、のんびりする週末', DateTime(2024, 5, 18)),
          ],
          // 相手の新着 (保存した場所) と、あの日のこと (1 か月前の思い出)
          places: [
            ...data().places,
            Place(
              id: 'cafe',
              name: '海辺のカフェと、となりのパン屋さん',
              addedBy: 'you',
              createdAt: DateTime(2024, 4, 30),
              updatedAt: DateTime(2024, 4, 30),
            ),
          ],
          memories: [
            Memory(
              createdAt: DateTime(2024),
              updatedAt: DateTime(2024),
              id: 'm',
              title: '桜並木の川沿いを歩いた日',
              date: DateTime(2024, 4, 1),
              createdBy: 'me',
            ),
          ],
        ),
        'home.nextPlan',
      );
      // 下の端まで送れている
      expect(find.byKey(const Key('home.lookBack.m')), findsOneWidget);
    });

    testWidgets('おでかけの直後の案内は、はみ出さない', (t) async {
      await scrollThrough(
        t,
        data().copyWith(plans: [plan('p', '水族館', DateTime(2024, 4, 28))]),
        'home.justWent',
      );
    });

    testWidgets('予定がないときの面は、はみ出さない', (t) async {
      await scrollThrough(t, data().copyWith(plans: []), 'home.suggest');
    });
  });
}
