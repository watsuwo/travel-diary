import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fakes.dart';

void main() {
  testWidgets('初めての起動はペアリングから始まり、はじめるとホームになる', (t) async {
    final repo = MemoryAppRepository();
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();

    expect(find.text('はじめる'), findsOneWidget);
    await t.enterText(find.byKey(const Key('pairing.name')), 'さき');
    await t.pump();
    await t.ensureVisible(find.byKey(const Key('pairing.startedOn')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('pairing.startedOn')));
    await t.pumpAndSettle();
    await t.tap(find.text('OK'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('pairing.start')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('pairing.start')));
    await t.pumpAndSettle();

    expect(find.byKey(const Key('home.hero')), findsOneWidget);
    // 付き合った日数は出さない
    expect(find.textContaining('日目'), findsNothing);
    expect(find.byKey(const Key('home.inviteCode')), findsOneWidget);
    expect(repo.data!.pair!.names[repo.data!.uid], 'さき');
  });

  testWidgets('下部タブで 5 つの画面を切り替えられる。上の見出しは出さない', (t) async {
    await t.pumpWidget(
      testApp(testOverrides(repo: MemoryAppRepository(seededData()))),
    );
    await t.pumpAndSettle();
    expect(find.byKey(const Key('home.hero')), findsOneWidget);
    expect(find.byType(AppBar), findsNothing);

    // タブごとに、その画面にだけある部品で見分ける
    for (final (label, key) in [
      ('カレンダー', const Key('calendar.add')),
      ('行きたい', const Key('places.add')),
      ('思い出', const Key('memories.add')),
    ]) {
      await t.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(label),
        ),
      );
      await t.pumpAndSettle();
      expect(find.byKey(key), findsOneWidget, reason: label);
      expect(find.byType(AppBar), findsNothing);
    }
    await t.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('設定'),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('あなたの呼び名'), findsOneWidget);
    expect(find.byType(AppBar), findsNothing);
  });
}
