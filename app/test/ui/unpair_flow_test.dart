// ペア解除: 設定から確認を 2 回経て解除し、ホームが解除済みの表示になる。
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:path/path.dart' as p;

import '../support/fakes.dart';
import 'flow_test.dart' show openTab;

/// 2024-05-01 に「1年前の今日」と「思い出にする？」が出るデータ。
AppData homeData() => seededData(withPartner: true).copyWith(
  plans: [
    Plan(
      createdAt: DateTime(2024),
      updatedAt: DateTime(2024),
      id: 'pn',
      title: '映画',
      date: DateTime(2024, 4, 28),
      createdBy: 'you',
    ),
  ],
  memories: [
    Memory(
      createdAt: DateTime(2024),
      updatedAt: DateTime(2024),
      id: 'm',
      title: '花火',
      date: DateTime(2023, 5, 1),
      createdBy: 'me',
    ),
  ],
);

void main() {
  testWidgets('設定から確認画面とダイアログを経て解除すると、ホームが解除済みになる', (t) async {
    final repo = MemoryAppRepository(homeData());
    final shared = <List<String>>[];
    await t.pumpWidget(testApp(testOverrides(repo: repo, shared: shared)));
    await t.pumpAndSettle();
    // 4/28 の映画は 3 日前なので、いちばん上の面に「思い出にする」を出す
    expect(find.byKey(const Key('home.makeMemory.pn')), findsOneWidget);
    // 1年前の今日は、まだ答えていない今日の質問より下にある
    await t.scrollUntilVisible(
      find.text('1年前の今日'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('1年前の今日'), findsOneWidget);

    await openTab(t, '設定');
    await t.pumpAndSettle();
    // 設定の一番下にあるので、見えるところまでスクロールする
    await t.scrollUntilVisible(
      find.byKey(const Key('settings.unpair')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('settings.unpair')));
    await t.pumpAndSettle();
    expect(find.textContaining('30日後に'), findsOneWidget);
    expect(find.textContaining('相手の承認はいりません'), findsOneWidget);

    // 1 回目のボタンだけでは解除しない。ダイアログでやめると解除しない
    await t.tap(find.byKey(const Key('unpair.submit')));
    await t.pumpAndSettle();
    expect(repo.data!.pair!.isUnpaired, isFalse);
    await t.tap(find.text('やめる').last);
    await t.pumpAndSettle();
    expect(repo.data!.pair!.isUnpaired, isFalse);
    expect(find.byKey(const Key('unpair.submit')), findsOneWidget);

    await t.tap(find.byKey(const Key('unpair.submit')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('unpair.confirm')));
    await t.pumpAndSettle();

    expect(repo.data!.pair!.unpairedAt, fixedToday);
    expect(repo.data!.pair!.unpairedBy, 'me');
    // ホームのタブを開くと、解除済みの表示になる
    await openTab(t, 'ホーム');
    expect(find.text('ペアを解除しました'), findsOneWidget);
    // 数は数字の書体で分けて出すので、読み上げの文で確かめる
    expect(
      find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == 'あと30日',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('2024年5月31日'), findsOneWidget);
    expect(find.text('1年前の今日'), findsNothing);
    expect(find.byKey(const Key('home.makeMemory.pn')), findsNothing);
    expect(find.byKey(const Key('home.hero')), findsNothing);

    // 解除したあとは、新しく足すボタンを出さない
    await t.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('アルバム'),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byKey(const Key('memories.add')), findsNothing);
    await t.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('ホーム'),
      ),
    );
    await t.pumpAndSettle();

    // 書き出すと、JSON を共有シートに渡す (ファイルの読み書きは本物なので runAsync で待つ)
    await t.runAsync(() async {
      await t.tap(find.byKey(const Key('home.export')));
      for (var i = 0; i < 50 && shared.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await t.pumpAndSettle();
    expect(shared, hasLength(1));
    expect(p.basename(shared.single.first), 'odekake.json');

    // はじめからやり直すと、確認のあとペアリングに戻る
    await t.tap(find.byKey(const Key('home.startOver')));
    await t.pumpAndSettle();
    // 写真のフォルダを消すのも本物のファイル操作なので runAsync で待つ
    await t.tap(find.text('削除'));
    await t.pumpAndSettle();
    await t.runAsync(() async {
      for (var i = 0; i < 50 && repo.data!.pair != null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await t.pumpAndSettle();
    expect(find.text('はじめる'), findsOneWidget);
    expect(repo.data!.pair, isNull);
    expect(repo.data!.memories, isEmpty);
  });

  testWidgets('解除から日がたつと、残りの日数が減り、設定は解除済みになる', (t) async {
    final d = homeData();
    final repo = MemoryAppRepository(
      d.copyWith(
        pair: d.pair!.unpair(by: 'you', at: DateTime(2024, 4, 21, 9)),
      ),
    );
    // 2024-05-01 10:00 は解除から 10 日と 1 時間後
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    // 数は数字の書体で分けて出すので、読み上げの文で確かめる
    expect(
      find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == 'あと20日',
      ),
      findsOneWidget,
    );
    expect(find.text('1年前の今日'), findsNothing);

    await openTab(t, '設定');
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      find.text('ペアは解除済みです'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('ペアは解除済みです'), findsOneWidget);
    expect(find.byKey(const Key('settings.unpair')), findsNothing);
  });

  testWidgets('相手がまだ加わっていないときは、設定にペアの解除を出さない', (t) async {
    final repo = MemoryAppRepository(seededData());
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    await openTab(t, '設定');
    await t.pumpAndSettle();
    expect(find.byKey(const Key('settings.unpair')), findsNothing);
  });
}
