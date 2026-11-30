// カレンダーの月の表の下に、表示している月と次の月の予定と記念日を、日付順の一覧で出す (docs/DESIGN.md「07 カレンダーの一覧」)。
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/ui/calendar_tab.dart';

import '../support/fakes.dart';
import 'flow_test.dart' show openTab;

void main() {
  AppData data() => seededData(withPartner: true).copyWith(
    plans: [
      Plan(id: 'a', title: '水族館', date: DateTime(2024, 5, 11), createdBy: 'me'),
      Plan(id: 'b', title: '花火', date: DateTime(2024, 6, 8), createdBy: 'you'),
      Plan(
        id: 'c',
        title: '7月の予定',
        date: DateTime(2024, 7, 6),
        createdBy: 'me',
      ),
      Plan(id: 'd', title: '先週', date: DateTime(2024, 4, 27), createdBy: 'me'),
    ],
  );

  Future<void> scrollTo(WidgetTester t, Finder f) => t.scrollUntilVisible(
    f,
    200,
    scrollable: find
        .descendant(
          of: find.byType(CalendarTab),
          matching: find.byType(Scrollable),
        )
        .first,
  );

  testWidgets('今月と来月の予定と記念日を、月ごとに日付順で出す。ほかの月の予定は出さない', (t) async {
    await t.pumpWidget(
      testApp(testOverrides(repo: MemoryAppRepository(data()))),
    );
    await t.pumpAndSettle();
    await openTab(t, 'カレンダー');

    await scrollTo(t, find.text('2024年5月の予定'));
    expect(find.text('2024年5月の予定'), findsOneWidget);
    // 付き合った日 (4/1) から 1 か月の記念日 (5/1) も同じ一覧に入る
    await scrollTo(t, find.byKey(const Key('calendar.special.2024-05-01')));
    expect(find.text('1か月記念日'), findsWidgets);
    await scrollTo(t, find.byKey(const Key('calendar.plan.a')));
    await scrollTo(t, find.byKey(const Key('calendar.plan.b')));
    expect(find.text('2024年6月の予定'), findsOneWidget);
    expect(find.byKey(const Key('calendar.plan.c')), findsNothing);
    expect(find.byKey(const Key('calendar.plan.d')), findsNothing);
  });

  testWidgets('予定も記念日もない日を押すと、そう出して、その日に追加できる', (t) async {
    await t.pumpWidget(
      testApp(testOverrides(repo: MemoryAppRepository(data()))),
    );
    await t.pumpAndSettle();
    await openTab(t, 'カレンダー');
    expect(find.byKey(const Key('calendar.dayEmpty')), findsNothing);

    await t.tap(find.byKey(const Key('calendar.day.5-15')));
    await t.pumpAndSettle();
    await scrollTo(t, find.byKey(const Key('calendar.dayEmpty')));
    expect(find.byKey(const Key('calendar.dayEmpty')), findsOneWidget);
    await t.ensureVisible(find.byKey(const Key('calendar.dayAdd')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('calendar.dayAdd')));
    await t.pumpAndSettle();
    expect(find.text('予定の追加'), findsOneWidget);
    expect(find.text('5月15日(水)'), findsOneWidget);
  });
}
