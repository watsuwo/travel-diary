import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:odekake_techo/domain/models.dart';

import 'package:odekake_techo/data/hint_store.dart';

import 'support/fakes.dart';
import 'ui/flow_test.dart' show openTab;

void main() {
  testWidgets('初めての起動はペアリングから始まり、はじめるとホームになる', (t) async {
    final repo = MemoryAppRepository();
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();

    expect(find.text('はじめる'), findsOneWidget);
    await t.enterText(find.byKey(const Key('pairing.name')), 'さき');
    await t.pump();
    await t.ensureVisible(find.byKey(const Key('pairing.birthday')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('pairing.birthday')));
    await t.pumpAndSettle();
    await t.tap(find.text('OK'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('pairing.start')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('pairing.start')));
    await t.pumpAndSettle();

    expect(find.byKey(const Key('home.hero')), findsOneWidget);
    // 付き合った日は、はじめに聞かない (入れるまで記念日も出さない)
    expect(repo.data!.pair!.startedOn, isNull);
    // 誕生日は、はじめに記念日として登録する
    final birthday = repo.data!.specialDays.single;
    expect(birthday.kind, SpecialDayKind.birthday);
    expect(birthday.title, 'さき');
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

  testWidgets('はじめは、ホームに「はじめに」の案内を出す。「使い方を見る」で使い方を開き、閉じたら出さない', (t) async {
    final hints = MemoryHintStore();
    await t.pumpWidget(
      testApp(
        testOverrides(
          repo: MemoryAppRepository(seededData()),
          hints: hints,
          welcome: true,
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byKey(const Key('home.welcome')), findsOneWidget);

    await t.ensureVisible(find.byKey(const Key('home.welcome.more')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('home.welcome.more')));
    await t.pumpAndSettle();
    expect(find.text('ほかのアプリから共有する'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();

    await t.ensureVisible(find.byKey(const Key('home.welcome.close')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('home.welcome.close')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('home.welcome')), findsNothing);
    expect(hints.dismissed, contains('welcome'));
  });

  testWidgets('使い方は、設定と、行きたいが空のときの「共有のしかた」から開ける', (t) async {
    await t.pumpWidget(
      testApp(testOverrides(repo: MemoryAppRepository(seededData()))),
    );
    await t.pumpAndSettle();
    await openTab(t, '行きたい');
    await t.tap(find.byKey(const Key('places.howToShare')));
    await t.pumpAndSettle();
    expect(find.text('ほかのアプリから共有する'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();

    await openTab(t, '設定');
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('settings.howTo')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('settings.howTo')));
    await t.pumpAndSettle();
    expect(find.text('ほかのアプリから共有する'), findsOneWidget);
  });
}
