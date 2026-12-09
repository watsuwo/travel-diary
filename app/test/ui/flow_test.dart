// 行きたい → 予定 → 思い出 の一周 (設計書のコア体験) を画面で通す。
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/ui/home_tab.dart';
import 'package:odekake_techo/ui/ticket.dart';

import '../support/fakes.dart';

Future<void> openTab(WidgetTester t, String label) async {
  await t.tap(
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label)),
  );
  await t.pumpAndSettle();
}

/// 数字の書体で出した日付 (切符の日付「5.4 土曜日」)。日本語の「5月4日(土)」の文字は出ないので、日付で探す。
Finder findTicketDate(DateTime date) =>
    find.byWidgetPredicate((w) => w is TicketDate && w.date == date);

void main() {
  testWidgets('行きたい場所を保存し、この日行くで予定にすると、ホームに次のおでかけが出る', (t) async {
    final repo = MemoryAppRepository(seededData());
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();

    await openTab(t, '行きたい');
    await t.tap(find.byKey(const Key('places.add')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('save.name')), '海辺のカフェ');
    await t.pump();
    // タグは、はじめは選ばれていない
    await t.tap(find.byKey(const Key('save.tag.food')));
    await t.pump();
    await t.tap(find.byKey(const Key('save.submit')));
    await t.pumpAndSettle();

    expect(find.text('海辺のカフェ'), findsOneWidget);

    await t.tap(find.text('海辺のカフェ'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('place.schedule')));
    await t.pumpAndSettle();
    // 2024-05-01 (水) の次の週末は 5/4 (土)
    expect(findTicketDate(DateTime(2024, 5, 4)), findsOneWidget);
    await t.tap(find.byKey(const Key('datePick.suggestion0')));
    await t.pumpAndSettle();

    final plan = repo.data!.plans.single;
    expect(plan.date, DateTime(2024, 5, 4));
    expect(plan.firstPlaceId, repo.data!.places.single.id);
    // 入れたことの知らせには「元に戻す」がある。出ている間も、保存のボタンは知らせに隠れず押せる
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.byKey(const Key('datePick.undo')), findsOneWidget);
    expect(find.byKey(const Key('places.add')).hitTestable(), findsOneWidget);
    // 一覧には、予定の日が出る
    expect(placeStatus('5月4日(土)に行く予定'), findsOneWidget);

    // タブを替えたら、知らせは閉じる (別のタブの話に見えないように)
    await openTab(t, 'ホーム');
    expect(find.byType(SnackBar), findsNothing);
    expect(
      find.descendant(of: find.byType(HomeTab), matching: find.text('海辺のカフェ')),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel(RegExp('5月4日\\(土\\)・あと3日')), findsOneWidget);

    await openTab(t, '思い出');
    await t.tap(find.byKey(const Key('memories.add')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('memory.title')), findsOneWidget);
  });

  testWidgets('続けて予定に入れても、知らせは最後の 1 つだけ。タブを替えたら、前の知らせも出てこない', (t) async {
    final repo = MemoryAppRepository(seededData());
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    await openTab(t, '行きたい');
    for (final name in ['海辺のカフェ', '水族館']) {
      await t.tap(find.byKey(const Key('places.add')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('save.name')), name);
      await t.pump();
      await t.tap(find.byKey(const Key('save.tag.sightseeing')));
      await t.pump();
      await t.tap(find.byKey(const Key('save.submit')));
      await t.pumpAndSettle();
    }

    for (final name in ['海辺のカフェ', '水族館']) {
      await t.tap(find.text(name));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('place.schedule')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('datePick.suggestion0')));
      await t.pumpAndSettle();
    }
    expect(repo.data!.plans, hasLength(2));
    // 前の知らせは閉じ、最後に入れた予定の知らせだけが出ている
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.textContaining('「水族館」を予定に入れました'), findsOneWidget);

    // タブを替えたら閉じ、待っていた前の知らせ (「元に戻す」付き) が別のタブで出てこない
    await openTab(t, 'カレンダー');
    expect(find.byType(SnackBar), findsNothing);
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('終わった予定は、ホームの面の「思い出にする」から思い出にできる', (t) async {
    final repo = MemoryAppRepository(seededData());
    // 予定の日に、予定を入れておく
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    await openTab(t, 'カレンダー');
    await t.tap(find.byKey(const Key('calendar.add')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('plan.title')), '水族館');
    await t.pump();
    await t.tap(find.byKey(const Key('plan.save')));
    await t.pumpAndSettle();
    expect(repo.data!.plans.single.date, DateTime(2024, 5, 1));

    // 翌日に開き直す
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(
      testApp(testOverrides(repo: repo, now: DateTime(2024, 5, 2, 8))),
    );
    await t.pumpAndSettle();
    final planId = repo.data!.plans.single.id;
    expect(find.byKey(const Key('home.justWent')), findsOneWidget);
    await t.tap(find.byKey(Key('home.makeMemory.$planId')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('memory.save')));
    await t.pumpAndSettle();

    final memory = repo.data!.memories.single;
    expect(memory.title, '水族館');
    expect(memory.planId, repo.data!.plans.single.id);
    expect(find.byKey(const Key('home.justWent')), findsNothing);

    await openTab(t, '思い出');
    expect(find.text('水族館'), findsOneWidget);
  });
}

/// 行きたい一覧の切符は、行く日・行った日を半券に数字で出し、「◯日に行く予定」は切符の読み上げで読む。
Finder placeStatus(String text) =>
    find.bySemanticsLabel(RegExp(RegExp.escape(text)));
