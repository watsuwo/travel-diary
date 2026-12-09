// 端末が英語なら、画面が英語になる (タブ・見出し・日付)。ほかのテストは日本語に固定している。
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/ui/calendar_tab.dart';

import '../support/fakes.dart';

void main() {
  const en = Locale('en');

  testWidgets('初めての起動のペアリングが英語で出る', (t) async {
    await t.pumpWidget(
      testApp(testOverrides(repo: MemoryAppRepository()), locale: en),
    );
    await t.pumpAndSettle();
    expect(find.text('Odekake Techo'), findsOneWidget);
    expect(find.text('Get started'), findsOneWidget);
    expect(find.text('Join with code'), findsOneWidget);
    await t.tap(find.text('Join with code'));
    await t.pumpAndSettle();
    expect(find.text('Invite code'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Join'), findsOneWidget);
  });

  testWidgets('ホームと 5 つのタブが英語で出る', (t) async {
    await t.pumpWidget(
      testApp(
        testOverrides(repo: MemoryAppRepository(seededData())),
        locale: en,
      ),
    );
    await t.pumpAndSettle();

    // 2024-04-01 から 2024-05-01 は、今日が 1 か月の記念日
    expect(find.text('1-month anniversary'), findsOneWidget);
    expect(find.text('Where to next?'), findsOneWidget);
    expect(find.text('Invite your partner'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Settings'),
      ),
      findsOneWidget,
    );

    Future<void> openTab(String label) async {
      await t.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(label),
        ),
      );
      await t.pumpAndSettle();
    }

    await openTab('Calendar');
    expect(find.text('May 2024'), findsOneWidget);
    await t.scrollUntilVisible(
      find.text('1-month anniversary'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(CalendarTab),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    // 一覧は月ごとの見出しの下に、予定と記念日を分けて並べる
    expect(find.text('Plans in May 2024'), findsOneWidget);
    expect(find.text('Anniversaries in May 2024'), findsOneWidget);
    // 日付は左に数字の書体で (5.1 と英語の曜日)
    expect(
      find.descendant(
        of: find.byKey(const Key('calendar.special.2024-05-01')),
        matching: find.text('Wed'),
      ),
      findsOneWidget,
    );
    expect(find.text('1-month anniversary'), findsOneWidget);

    await openTab('Places');
    // 場所がまだないので、検索欄と絞り込みの札は出さない
    expect(find.byKey(const Key('list.search')), findsNothing);
    expect(find.textContaining('No places yet.'), findsOneWidget);

    await openTab('Memories');
    expect(find.textContaining('No memories yet.'), findsOneWidget);

    await openTab('Home');
    expect(find.text('Where to next?'), findsOneWidget);
  });
}
