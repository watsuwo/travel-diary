// カレンダーの祝日: 日付の下に菱形、選ぶと名前を 1 行、一覧の見出しに名前、凡例、読み上げ。
// 祝日の計算は test/domain/holidays_test.dart。
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/ui/theme.dart';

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

  testWidgets('祝日のある月は、祝日の日に菱形を出し、凡例にも出す。ない月は出さない', (t) async {
    await openCalendar(t); // 2024 年 5 月
    for (final d in ['2024-05-03', '2024-05-04', '2024-05-05', '2024-05-06']) {
      expect(find.byKey(Key('calendar.holiday.$d')), findsOneWidget);
    }
    expect(find.byKey(const Key('calendar.holiday.2024-05-07')), findsNothing);
    final legend = find.byKey(const Key('calendar.legend'));
    expect(
      find.descendant(of: legend, matching: find.text('祝日')),
      findsOneWidget,
    );

    // 祝日のない月 (2024 年 6 月)
    await t.tap(find.byTooltip('次の月'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('calendar.holiday.line')), findsNothing);
    expect(
      find.descendant(of: legend, matching: find.text('祝日')),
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
    expect(find.text('5月3日(金)・憲法記念日'), findsOneWidget);
    expect(find.byKey(const Key('calendar.entry.2024-05-04')), findsNothing);
  });

  testWidgets('祝日の日付は青い字、祝日でない日は変えない。予定のある祝日は予定の色', (t) async {
    await openCalendar(t, plans: [_plan('箱根', DateTime(2024, 5, 3))]);
    Color? colorOf(String day) => t
        .widget<Text>(
          find.descendant(
            of: find.byKey(Key('calendar.day.5-$day')),
            matching: find.text(day),
          ),
        )
        .style
        ?.color;
    expect(colorOf('6'), AppTheme.holidayLight);
    expect(colorOf('7'), isNull);
    // 5/3 は祝日で予定もある。字は予定のテラコッタ (青にすると、予定の塗りと取り違える)
    expect(colorOf('3'), AppTheme.lightScheme.primary);
    // 菱形は、予定のある祝日でも青
    final diamond = t.widget<ColoredBox>(
      find.descendant(
        of: find.byKey(const Key('calendar.holiday.2024-05-03')),
        matching: find.byType(ColoredBox),
      ),
    );
    expect(diamond.color, AppTheme.holidayLight);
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
