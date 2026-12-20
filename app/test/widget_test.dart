import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:odekake_techo/domain/models.dart';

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
    await chooseWheelDate(t);
    await t.ensureVisible(find.byKey(const Key('pairing.start')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('pairing.start')));
    await t.pumpAndSettle();

    // ホームの前に、使い方を 1 回だけ見せる
    expect(find.text('お出かけ手帳の使い方'), findsOneWidget);
    expect(find.byKey(const Key('home.hero')), findsNothing);
    await t.tap(find.byKey(const Key('intro.start')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('home.hero')), findsOneWidget);
    expect(find.text('お出かけ手帳の使い方'), findsNothing);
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

  testWidgets('下部タブで 6 つの画面を切り替えられる。上の見出しは出さない', (t) async {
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
      ('アルバム', const Key('memories.add')),
      ('記録', const Key('record.empty')),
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

  testWidgets('すでにペアがあるときは、使い方を出さずにホームから始める', (t) async {
    await t.pumpWidget(
      testApp(testOverrides(repo: MemoryAppRepository(seededData()))),
    );
    await t.pumpAndSettle();
    expect(find.text('お出かけ手帳の使い方'), findsNothing);
    expect(find.byKey(const Key('home.hero')), findsOneWidget);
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
    await t.scrollUntilVisible(
      find.byKey(const Key('settings.howTo')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await t.ensureVisible(find.byKey(const Key('settings.howTo')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('settings.howTo')));
    await t.pumpAndSettle();
    expect(find.text('ほかのアプリから共有する'), findsOneWidget);
  });
}
