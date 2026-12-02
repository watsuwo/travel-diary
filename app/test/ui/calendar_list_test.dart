// カレンダーの月の表の下に、表示している月の予定と記念日を、日付順の一覧で出す (docs/DESIGN.md「07 カレンダーの一覧」)。
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/ui/calendar_tab.dart';

import '../support/fakes.dart';
import 'flow_test.dart' show openTab;

void main() {
  AppData data() => seededData(withPartner: true).copyWith(
    plans: [
      Plan(
        createdAt: DateTime(2024),
        updatedAt: DateTime(2024),
        id: 'a',
        title: '水族館',
        date: DateTime(2024, 5, 11),
        createdBy: 'me',
      ),
      Plan(
        createdAt: DateTime(2024),
        updatedAt: DateTime(2024),
        id: 'b',
        title: '花火',
        date: DateTime(2024, 6, 8),
        createdBy: 'you',
      ),
      Plan(
        createdAt: DateTime(2024),
        updatedAt: DateTime(2024),
        id: 'c',
        title: '7月の予定',
        date: DateTime(2024, 7, 6),
        createdBy: 'me',
      ),
      Plan(
        createdAt: DateTime(2024),
        updatedAt: DateTime(2024),
        id: 'd',
        title: '先週',
        date: DateTime(2024, 4, 27),
        createdBy: 'me',
      ),
    ],
  );

  // 送りすぎて端で伸びた分が戻るまで待つ (戻る前だと、次に探す行が上に隠れる)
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

  testWidgets('表示している月の予定と記念日を、日付順で出す。ほかの月の予定は出さない', (t) async {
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
    // 次の月 (6 月) の予定は、月を送ってから出す
    expect(find.text('2024年6月の予定'), findsNothing);
    expect(find.byKey(const Key('calendar.plan.b')), findsNothing);
    expect(find.byKey(const Key('calendar.plan.c')), findsNothing);
    expect(find.byKey(const Key('calendar.plan.d')), findsNothing);
  });

  testWidgets('月を送ると、一覧もその月にする', (t) async {
    await t.pumpWidget(
      testApp(testOverrides(repo: MemoryAppRepository(data()))),
    );
    await t.pumpAndSettle();
    await openTab(t, 'カレンダー');
    await t.tap(find.byTooltip('次の月'));
    await t.pumpAndSettle();
    await scrollTo(t, find.byKey(const Key('calendar.plan.b')));
    expect(find.text('2024年6月の予定'), findsOneWidget);
    expect(find.byKey(const Key('calendar.plan.a')), findsNothing);
  });

  testWidgets('年月を選んだらその月の予定を追加でき、今日に戻れる', (t) async {
    await t.pumpWidget(
      testApp(testOverrides(repo: MemoryAppRepository(data()))),
    );
    await t.pumpAndSettle();
    await openTab(t, 'カレンダー');
    await t.tap(find.byTooltip('次の月'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('calendar.add')));
    await t.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const Key('plan.date')),
        matching: find.text('6月1日(土)'),
      ),
      findsOneWidget,
    );
    Navigator.of(t.element(find.text('予定の追加'))).pop();
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('diary.month.choose')));
    await t.pumpAndSettle();
    await chooseWheelDate(t, DateTime(2019, 8));
    expect(find.text('2019年8月'), findsOneWidget);
    await t.tap(find.text('今日'));
    await t.pumpAndSettle();
    expect(find.text('2024年5月'), findsOneWidget);
  });

  testWidgets('日付を選ぶシートの年月は、別のシートを重ねず、中でホイールに切り替えて選ぶ', (t) async {
    await t.pumpWidget(
      testApp(testOverrides(repo: MemoryAppRepository(data()))),
    );
    await t.pumpAndSettle();
    await openTab(t, 'カレンダー');
    await t.tap(find.byKey(const Key('calendar.add')));
    await t.pumpAndSettle();
    // 予定の追加のシートの上に、日付のシートが開く
    final sheets = find.byType(BottomSheet).evaluate().length;
    await t.tap(find.byKey(const Key('plan.date')));
    await t.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNWidgets(sheets + 1));
    await t.tap(find.byKey(const Key('diary.month.choose')).last);
    await t.pumpAndSettle();
    // 年月のホイールは、日付のシートの中に出る (シートは増えない)
    expect(find.byKey(const Key('date.wheel')), findsOneWidget);
    expect(find.byType(BottomSheet), findsNWidgets(sheets + 1));
    await chooseWheelDate(t, DateTime(2023, 8));
    expect(find.byType(BottomSheet), findsNWidgets(sheets + 1));
    expect(find.byKey(const Key('date.wheel')), findsNothing);
    // 月の表に戻り、その月の日を選んで決められる
    expect(find.text('2023年8月'), findsOneWidget);
    await t.tap(find.byKey(const Key('calendar.day.8-15')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('diary.date.done')));
    await t.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNWidgets(sheets));
    expect(
      find.descendant(
        of: find.byKey(const Key('plan.date')),
        matching: find.text('8月15日(火)'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('予定も記念日もない日を押しても、その日の欄は出さない。右下の追加ボタンでその日に足せる', (t) async {
    await t.pumpWidget(
      testApp(testOverrides(repo: MemoryAppRepository(data()))),
    );
    await t.pumpAndSettle();
    await openTab(t, 'カレンダー');

    await t.tap(find.byKey(const Key('calendar.day.5-15')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('calendar.dayEmpty')), findsNothing);
    expect(find.text('5月15日(水)'), findsNothing);
    await t.tap(find.byKey(const Key('calendar.add')));
    await t.pumpAndSettle();
    expect(find.text('予定の追加'), findsOneWidget);
    expect(find.text('5月15日(水)'), findsOneWidget);
  });

  testWidgets('記念日の日も、月の表で塗る。一覧では予定と同じカードの形で出す', (t) async {
    await t.pumpWidget(
      testApp(
        testOverrides(
          repo: MemoryAppRepository(
            data().copyWith(
              specialDays: [
                SpecialDay(
                  createdAt: DateTime(2024),
                  updatedAt: DateTime(2024),
                  id: 'bd',
                  kind: SpecialDayKind.birthday,
                  title: 'けんた',
                  date: DateTime(1998, 5, 20),
                  createdBy: 'you',
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await openTab(t, 'カレンダー');

    Color? fill(String day) {
      final box = t.widget<Container>(
        find
            .descendant(
              of: find.byKey(Key('calendar.day.$day')),
              matching: find.byType(Container),
            )
            .first,
      );
      return (box.decoration as BoxDecoration?)?.color;
    }

    final scheme = Theme.of(t.element(find.byType(CalendarTab))).colorScheme;
    // 5/20 は誕生日、5/11 は予定、5/12 は何もない (5/1 は今日で、選んでいるので塗りつぶし)
    expect(fill('5-20'), scheme.tertiary.withValues(alpha: 0.28));
    expect(fill('5-11'), scheme.primary.withValues(alpha: 0.16));
    expect(fill('5-12'), isNull);

    const special = Key('calendar.special.2024-05-20');
    await scrollTo(t, find.byKey(special));
    expect(
      find.descendant(of: find.byKey(special), matching: find.byType(Card)),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(special),
        matching: find.byIcon(Icons.cake_outlined),
      ),
      findsOneWidget,
    );
  });
}
