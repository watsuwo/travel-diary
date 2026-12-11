// 何日も続く予定 (旅行など) を、予定の日付のシートで期間として選び、カレンダー・ホームに出す (docs/DESIGN.md「07 何日も続く予定」)。
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/ui/calendar_tab.dart';

import '../support/fakes.dart';
import 'flow_test.dart' show openTab;

void main() {
  // fixedToday は 2024-05-01 (水)
  Plan trip({DateTime? date, DateTime? endDate}) => Plan(
    createdAt: DateTime(2024),
    updatedAt: DateTime(2024),
    id: 'trip',
    title: '京都旅行',
    date: date ?? DateTime(2024, 5, 3),
    endDate: endDate ?? DateTime(2024, 5, 5),
    createdBy: 'me',
  );

  Future<void> scrollTo(WidgetTester t, Finder f) async {
    await t.scrollUntilVisible(
      f,
      200,
      scrollable: find
          .descendant(
            of: find.byType(CalendarTab),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await t.pumpAndSettle();
  }

  /// 日付のシートの中の日 (後ろのカレンダーのタブにも同じ Key の日があるので、上に開いたシートの方)。
  Finder sheetDay(int month, int day) =>
      find.byKey(Key('calendar.day.$month-$day')).last;

  testWidgets('日付のシートで 2 つの日を続けて押すと期間になり、何日も続く予定として足せる', (t) async {
    final repo = MemoryAppRepository(seededData(withPartner: true));
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    await openTab(t, 'カレンダー');
    await t.tap(find.byKey(const Key('calendar.add')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('plan.title')), '京都旅行');
    await t.tap(find.byKey(const Key('plan.date')));
    await t.pumpAndSettle();

    // 1 日だけのときは、期間にできることを添え、ボタンは「この日にする」
    expect(find.text('別の日も押すと、期間にできます'), findsOneWidget);
    await t.tap(sheetDay(5, 5));
    await t.pumpAndSettle();
    expect(find.text('この日にする'), findsOneWidget);
    // 前の日を押すと、そちらが初日になる
    await t.tap(sheetDay(5, 3));
    await t.pumpAndSettle();
    expect(find.text('5月3日(金)〜5月5日(日)'), findsOneWidget);
    await t.tap(find.text('この期間にする'));
    await t.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const Key('plan.date')),
        matching: find.text('5月3日(金)〜5月5日(日)'),
      ),
      findsOneWidget,
    );

    await t.tap(find.byKey(const Key('plan.save')));
    await t.pumpAndSettle();
    final added = repo.data!.plans.last;
    expect(added.date, DateTime(2024, 5, 3));
    expect(added.lastDay, DateTime(2024, 5, 5));
    expect(added.toJson()['endDate'], '2024-05-05');
  });

  testWidgets('期間を選んだあとにもう 1 回押すと、その日 1 日から選び直す。14 日より長い期間にはしない', (t) async {
    final repo = MemoryAppRepository(seededData(withPartner: true));
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    await openTab(t, 'カレンダー');
    await t.tap(find.byKey(const Key('calendar.add')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('plan.date')));
    await t.pumpAndSettle();

    await t.tap(sheetDay(5, 2));
    await t.pumpAndSettle();
    await t.tap(sheetDay(5, 4));
    await t.pumpAndSettle();
    expect(find.text('5月2日(木)〜5月4日(土)'), findsOneWidget);
    await t.tap(sheetDay(5, 20));
    await t.pumpAndSettle();
    expect(find.textContaining('〜'), findsNothing);
    // 5/20 から 5/2 は 19 日になるので、期間にせず 5/2 から選び直す
    await t.tap(sheetDay(5, 2));
    await t.pumpAndSettle();
    expect(find.textContaining('〜'), findsNothing);
    // 5/2〜5/15 の 14 日はよい
    await t.tap(sheetDay(5, 15));
    await t.pumpAndSettle();
    expect(find.text('5月2日(木)〜5月15日(水)'), findsOneWidget);
  });

  testWidgets('カレンダーの一覧では初日に 1 行だけ出し、最後の日と日数を添える。期間のどの日を押しても送る', (t) async {
    final repo = MemoryAppRepository(
      seededData(withPartner: true).copyWith(plans: [trip()]),
    );
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    await openTab(t, 'カレンダー');

    await scrollTo(t, find.byKey(const Key('calendar.plan.trip')));
    expect(find.byKey(const Key('calendar.plan.trip')), findsOneWidget);
    expect(find.byKey(const Key('calendar.entry.2024-05-03')), findsOneWidget);
    expect(find.byKey(const Key('calendar.entry.2024-05-04')), findsNothing);
    expect(find.text('5月5日(日)まで'), findsOneWidget);
  });

  testWidgets('前の月から続く予定は、その月の 1 日の欄に出す', (t) async {
    final repo = MemoryAppRepository(
      seededData(withPartner: true).copyWith(
        plans: [
          trip(date: DateTime(2024, 4, 29), endDate: DateTime(2024, 5, 2)),
        ],
      ),
    );
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    await openTab(t, 'カレンダー');
    await scrollTo(t, find.byKey(const Key('calendar.plan.trip')));
    expect(find.byKey(const Key('calendar.entry.2024-05-01')), findsOneWidget);
    expect(find.text('5月2日(木)まで'), findsOneWidget);
  });

  testWidgets('旅行の途中は、ホームの次のおでかけに「今日」として出す', (t) async {
    final repo = MemoryAppRepository(
      seededData(withPartner: true).copyWith(
        plans: [
          trip(date: DateTime(2024, 4, 30), endDate: DateTime(2024, 5, 2)),
        ],
      ),
    );
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('home.nextPlan')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('home.nextPlan')),
        matching: find.text('今日'),
      ),
      findsOneWidget,
    );
    // 思い出にする？は、最後の日が過ぎるまで出さない
    expect(find.byKey(const Key('home.justWent')), findsNothing);
  });
}
