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
    expect(find.text('Odekake'), findsOneWidget);
    expect(find.text('Get started'), findsOneWidget);
    expect(find.text('Join with code'), findsOneWidget);
    await t.tap(find.text('Join with code'));
    await t.pumpAndSettle();
    expect(find.text('Join with invite code'), findsOneWidget);
  });

  testWidgets('ホームと 4 つのタブが英語で出る', (t) async {
    await t.pumpWidget(
      testApp(
        testOverrides(repo: MemoryAppRepository(seededData())),
        locale: en,
      ),
    );
    await t.pumpAndSettle();

    // 2024-04-01 から 2024-05-01 は、今日が 1 か月の記念日
    expect(
      find.text('Next: 1-month anniversary (Wed, May 1 · Today)'),
      findsOneWidget,
    );
    expect(find.text('No outing planned yet'), findsOneWidget);
    expect(find.text('Invite your partner'), findsOneWidget);
    expect(find.byTooltip('Settings'), findsOneWidget);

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
    expect(
      find.descendant(of: find.byType(AppBar), matching: find.text('Calendar')),
      findsOneWidget,
    );
    expect(find.text('May 2024'), findsOneWidget);
    await t.scrollUntilVisible(
      find.text('No plans'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(CalendarTab),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('Wed, May 1'), findsOneWidget);
    expect(find.text('1-month anniversary'), findsOneWidget);
    expect(find.text('No plans'), findsOneWidget);

    await openTab('Places');
    expect(
      find.descendant(of: find.byType(AppBar), matching: find.text('Places')),
      findsOneWidget,
    );
    expect(find.text('All'), findsOneWidget);
    expect(find.text('Food'), findsOneWidget);
    expect(find.textContaining('No places yet.'), findsOneWidget);

    await openTab('Memories');
    expect(
      find.descendant(of: find.byType(AppBar), matching: find.text('Memories')),
      findsOneWidget,
    );
    expect(find.textContaining('No memories yet.'), findsOneWidget);

    await openTab('Home');
    expect(find.text('No outing planned yet'), findsOneWidget);
  });
}
