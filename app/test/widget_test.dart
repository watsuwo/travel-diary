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

  testWidgets('下部タブで 4 つの画面を切り替えられる', (t) async {
    await t.pumpWidget(
      testApp(testOverrides(repo: MemoryAppRepository(seededData()))),
    );
    await t.pumpAndSettle();
    expect(find.byKey(const Key('home.hero')), findsOneWidget);

    for (final (label, title) in [
      ('カレンダー', 'カレンダー'),
      ('行きたい', '行きたい'),
      ('思い出', '思い出'),
    ]) {
      await t.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(label),
        ),
      );
      await t.pumpAndSettle();
      expect(
        find.descendant(of: find.byType(AppBar), matching: find.text(title)),
        findsWidgets,
      );
    }
  });
}
