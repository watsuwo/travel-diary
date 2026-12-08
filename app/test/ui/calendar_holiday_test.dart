// カレンダーの祝日: 日付の数字の下に短い名前、選ぶと名前を 1 行、一覧の見出しに名前、読み上げ。
// 祝日の計算は test/domain/holidays_test.dart。
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/domain/models.dart';

import '../support/fakes.dart';
import 'flow_test.dart' show openTab;

Plan _plan(String title, DateTime date) => Plan(
  createdAt: DateTime(2024),
  updatedAt: DateTime(2024),
  id: title,
  title: title,
  date: date,
  createdBy: 'me',
);

void main() {
  void usePhone(WidgetTester t) {
    t.view.physicalSize = const Size(390, 844) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
  }

  Future<void> openCalendar(
    WidgetTester t, {
    Locale? locale,
    List<Plan> plans = const [],
  }) async {
    usePhone(t);
    final repo = MemoryAppRepository(seededData().copyWith(plans: plans));
    await t.pumpWidget(
      testApp(testOverrides(repo: repo), locale: locale ?? const Locale('ja')),
    );
    await t.pumpAndSettle();
    await openTab(t, locale?.languageCode == 'en' ? 'Calendar' : 'カレンダー');
  }

  testWidgets('祝日の日は、数字の下に短い名前を小さく出す。祝日でない日・ない月は出さない', (t) async {
    await openCalendar(t); // 2024 年 5 月
    Finder name(String ymd) => find.byKey(Key('calendar.holiday.$ymd'));
    expect(t.widget<Text>(name('2024-05-03')).data, '憲法記念');
    expect(find.text('みどり'), findsOneWidget);
    expect(find.text('こども'), findsOneWidget);
    expect(find.text('振替休日'), findsOneWidget);
    expect(name('2024-05-07'), findsNothing);
    // 祝日のない月 (2024 年 6 月)
    await t.tap(find.byTooltip('次の月'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('calendar.holiday.line')), findsNothing);
    expect(
      find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith(
              'calendar.holiday.2024-06',
            ),
      ),
      findsNothing,
    );
  });

  testWidgets('祝日を選ぶと名前を 1 行で出し、祝日でない日を選ぶと消える', (t) async {
    await openCalendar(t);
    expect(find.byKey(const Key('calendar.holiday.line')), findsNothing);
    await t.tap(find.byKey(const Key('calendar.day.5-6')));
    await t.pumpAndSettle();
    expect(find.text('祝日: 振替休日'), findsOneWidget);
    await t.tap(find.byKey(const Key('calendar.day.5-3')));
    await t.pumpAndSettle();
    expect(find.text('祝日: 憲法記念日'), findsOneWidget);
    await t.tap(find.byKey(const Key('calendar.day.5-7')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('calendar.holiday.line')), findsNothing);
  });

  testWidgets('一覧は、予定のある祝日の見出しに名前を添える。祝日だけの日は一覧に出さない', (t) async {
    await openCalendar(t, plans: [_plan('箱根', DateTime(2024, 5, 3))]);
    // 左の日付 (5.3 と曜日) の下に、祝日の名前を添える
    expect(
      find.descendant(
        of: find.byKey(const Key('calendar.entry.2024-05-03')),
        matching: find.text('憲法記念日'),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('calendar.entry.2024-05-04')), findsNothing);
  });

  testWidgets('日付は、祝日を読み上げる', (t) async {
    final handle = t.ensureSemantics();
    await openCalendar(t);
    expect(
      t.getSemantics(find.byKey(const Key('calendar.day.5-5'))),
      matchesSemantics(
        label: '5月5日(日)・祝日: こどもの日',
        isButton: true,
        hasSelectedState: true,
        hasTapAction: true,
      ),
    );
    handle.dispose();
  });

  testWidgets('英語の表示では、英語の名前で出す', (t) async {
    await openCalendar(t, locale: const Locale('en'));
    await t.tap(find.byKey(const Key('calendar.day.5-3')));
    await t.pumpAndSettle();
    expect(find.text('Holiday: Constitution Memorial Day'), findsOneWidget);
    await t.tap(find.byKey(const Key('calendar.day.5-6')));
    await t.pumpAndSettle();
    expect(find.text('Holiday: Substitute Holiday'), findsOneWidget);
  });
}
