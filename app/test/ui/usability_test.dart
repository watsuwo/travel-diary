// 使いやすさの決まり (docs/DESIGN.md「使いやすさ」「07 カレンダーの点」) を画面で確かめる。
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/domain/models.dart';

import '../support/fakes.dart';
import 'flow_test.dart' show openTab;

/// 1 回目の読み込みだけ失敗する置き場所 (圏外で開いたときなど)。
class FlakyAppRepository extends MemoryAppRepository {
  FlakyAppRepository(super.data);

  var loads = 0;

  @override
  Future<AppData?> load() async {
    if (loads++ == 0) throw StateError('offline');
    return super.load();
  }
}

Plan plan(String title, DateTime date) => Plan(
  createdAt: DateTime(2024),
  updatedAt: DateTime(2024),
  id: title,
  title: title,
  date: date,
  createdBy: 'me',
);

Place place(String name, PlaceTag tag) => Place(
  updatedAt: fixedToday,
  id: name,
  name: name,
  tag: tag,
  addedBy: 'me',
  createdAt: fixedToday,
);

/// スマートフォンの縦の画面 (iPhone 13 くらい)。テストの既定 (800x600) だと、カレンダーの表が縦に長くなり、
/// 凡例と選んだ日の予定が画面の外に出る。
void usePhone(WidgetTester t, {Size size = const Size(390, 844)}) {
  t.view.physicalSize = size * 3;
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
}

void main() {
  testWidgets('読み込めなかったら、もう一度読み込める', (t) async {
    final repo = FlakyAppRepository(seededData());
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    // 利用者向けの文と、例外の中身 (問い合わせ用) を分けて出す
    expect(find.text('データを読み込めませんでした。通信できる場所で、もう一度読み込んでください。'), findsOneWidget);
    expect(find.byKey(const Key('load.detail')), findsOneWidget);

    await t.tap(find.byKey(const Key('load.retry')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('home.hero')), findsOneWidget);
  });

  testWidgets('ホームの次のおでかけと今後の予定の行は予定の詳細を、記念日の行はカレンダーのその日を開く', (t) async {
    usePhone(t);
    final repo = MemoryAppRepository(
      seededData().copyWith(
        plans: [
          plan('水族館', DateTime(2024, 6, 8)),
          plan('花火', DateTime(2024, 7, 20)),
        ],
      ),
    );
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    final ids = {for (final p in repo.data!.plans) p.title: p.id};

    await t.tap(find.byKey(const Key('home.nextPlan')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('planDetail.title')), findsOneWidget);
    expect(find.text('水族館'), findsWidgets);
    Navigator.of(t.element(find.byKey(const Key('planDetail.title')))).pop();
    await t.pumpAndSettle();

    final row = find.byKey(Key('home.upcoming.${ids['花火']}'));
    await t.scrollUntilVisible(
      row,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await t.tap(row);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('planDetail.title')), findsOneWidget);
    expect(find.text('花火'), findsWidgets);
    Navigator.of(t.element(find.byKey(const Key('planDetail.title')))).pop();
    await t.pumpAndSettle();

    // 記念日の行は、今までどおりカレンダーのその日 (4/1 に付き合い始めたので、今日 5/1 が 1 か月)
    final anniversary = find.byKey(const Key('home.nextAnniversary'));
    await t.ensureVisible(anniversary);
    await t.tap(anniversary);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('planDetail.title')), findsNothing);
    expect(find.text('2024年5月'), findsOneWidget);
  });

  testWidgets('タグで絞り込んで 1 件もないときは、そう書き、条件を外せる', (t) async {
    final repo = MemoryAppRepository(
      seededData().copyWith(places: [place('海辺のカフェ', PlaceTag.food)]),
    );
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    await openTab(t, '行きたい');

    await t.tap(find.byKey(const Key('places.filters')));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(FilterChip, '旅行'));
    await t.pump();
    expect(find.text('条件に合う場所がありません。'), findsOneWidget);
    final apply = find.byKey(const Key('sheet.apply'));
    expect(t.widget<FilledButton>(apply).onPressed, isNull);
    await t.tap(find.byKey(const Key('sheet.clear')));
    await t.pump();
    expect(find.text('1件を見る'), findsOneWidget);
    await t.tap(apply);
    await t.pumpAndSettle();
    expect(find.text('海辺のカフェ'), findsOneWidget);
  });

  testWidgets('カレンダーの日付は、点の意味と、今日・選択中を読み上げる', (t) async {
    usePhone(t);
    final handle = t.ensureSemantics();
    final repo = MemoryAppRepository(
      seededData().copyWith(
        plans: [plan('水族館', DateTime(2024, 5, 1))],
        busy: {
          'you': {DateTime(2024, 5, 4)},
        },
      ),
    );
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    await openTab(t, 'カレンダー');

    // 5/1 は今日で、選んでいて、予定がある。付き合った日 (4/1) から 1 か月の記念日でもある
    expect(
      t.getSemantics(find.byKey(const Key('calendar.day.5-1'))),
      matchesSemantics(
        label: '5月1日(水)・今日・ふたりの予定・記念日',
        isButton: true,
        hasSelectedState: true,
        isSelected: true,
        hasTapAction: true,
      ),
    );
    expect(
      t.getSemantics(find.byKey(const Key('calendar.day.5-4'))),
      matchesSemantics(
        label: '5月4日(土)・祝日: みどりの日・予定あり',
        isButton: true,
        hasSelectedState: true,
        hasTapAction: true,
      ),
    );
    // 予定ありの人がいるので、凡例に予定ありも出る
    final legend = find.byKey(const Key('calendar.legend'));
    for (final text in ['ふたりの予定', '記念日', '予定あり']) {
      expect(
        find.descendant(of: legend, matching: find.text(text)),
        findsOneWidget,
      );
    }
    handle.dispose();
  });

  testWidgets('だれも端末カレンダーを読んでいなければ、凡例に予定ありを出さない', (t) async {
    usePhone(t);
    final repo = MemoryAppRepository(seededData());
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    await openTab(t, 'カレンダー');

    final legend = find.byKey(const Key('calendar.legend'));
    expect(
      find.descendant(of: legend, matching: find.text('ふたりの予定')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: legend, matching: find.text('予定あり')),
      findsNothing,
    );
  });

  testWidgets('文字をいちばん大きくしても、カレンダーの日付がはみ出さない', (t) async {
    final repo = MemoryAppRepository(
      seededData().copyWith(
        plans: [plan('水族館', DateTime(2024, 5, 1))],
        busy: {
          'you': {DateTime(2024, 5, 1)},
        },
      ),
    );
    t.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    // 小さい画面 (iPhone SE くらい)
    usePhone(t, size: const Size(375, 667));

    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    await openTab(t, 'カレンダー');
    // はみ出すと RenderFlex のオーバーフローで例外になる
    expect(t.takeException(), isNull);
    expect(find.byKey(const Key('calendar.day.5-1')), findsOneWidget);
  });
}
