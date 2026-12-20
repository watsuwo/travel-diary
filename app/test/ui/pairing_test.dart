import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/data/app_repository.dart';

import '../support/fakes.dart';

Future<void> chooseJoin(WidgetTester t) async {
  await t.tap(find.byKey(const Key('pairing.mode.join')));
  await t.pumpAndSettle();
}

void main() {
  // 「手帳への参加」を選んでから、呼び名を入れる
  Future<void> enterName(WidgetTester t) async {
    await chooseJoin(t);
    await t.enterText(find.byKey(const Key('pairing.name')), 'けんた');
    await t.pump();
    await t.ensureVisible(find.byKey(const Key('pairing.birthday')));
    await t.tap(find.byKey(const Key('pairing.birthday')));
    await t.pumpAndSettle();
    await chooseWheelDate(t);
  }

  testWidgets('はじめは手帳の作成。「手帳への参加」を選ぶと、参加の欄に替わる', (t) async {
    await t.pumpWidget(testApp(testOverrides(repo: MemoryAppRepository())));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('pairing.start')), findsOneWidget);
    expect(find.byKey(const Key('pairing.join')), findsNothing);
    expect(find.byKey(const Key('pairing.code')), findsNothing);
    await chooseJoin(t);
    expect(find.byKey(const Key('pairing.start')), findsNothing);
    expect(find.byKey(const Key('pairing.join')), findsOneWidget);
    // 参加では、招待コードも同じ画面の欄で入れる
    expect(find.byKey(const Key('pairing.code')), findsOneWidget);
    expect(
      find.text('相手から届いたメッセージを、まるごと貼り付けて参加します。招待コードだけを貼ってもかまいません。'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('pairing.startedOn')), findsNothing);
  });

  testWidgets('誕生日は、ホイールを回すまで「完了」を押せない (仮の日のまま入らないように)。選んだあとに開き直すと、すぐ押せる', (
    t,
  ) async {
    await t.pumpWidget(testApp(testOverrides(repo: MemoryAppRepository())));
    await t.pumpAndSettle();
    final field = find.byKey(const Key('pairing.birthday'));
    final done = find.byKey(const Key('date.done'));
    await t.ensureVisible(field);
    await t.tap(field);
    await t.pumpAndSettle();
    expect(t.widget<ButtonStyleButton>(done).onPressed, isNull);
    // 押せない理由を書く (仮の日が出ているだけで、まだ選んでいないため)
    expect(find.text('年・月・日を回して、選んでください。'), findsOneWidget);

    await chooseWheelDate(t, DateTime(1998, 5, 10));
    expect(find.text('1998年5月10日(日)'), findsOneWidget);

    await t.tap(field);
    await t.pumpAndSettle();
    expect(t.widget<ButtonStyleButton>(done).onPressed, isNotNull);
    // 選んだあとは、理由を出さない
    expect(find.byKey(const Key('date.turnHint')), findsNothing);
  });

  testWidgets('参加は、呼び名と誕生日と招待コードを入れるまで押せない', (t) async {
    await t.pumpWidget(testApp(testOverrides(repo: MemoryAppRepository())));
    await t.pumpAndSettle();
    await chooseJoin(t);
    final join = find.byKey(const Key('pairing.join'));
    expect(t.widget<ButtonStyleButton>(join).onPressed, isNull);
    // 名前だけでは押せない。誕生日も要る
    await t.enterText(find.byKey(const Key('pairing.name')), 'けんた');
    await t.pump();
    expect(t.widget<ButtonStyleButton>(join).onPressed, isNull);
    await enterName(t);
    expect(t.widget<ButtonStyleButton>(join).onPressed, isNull);
    await t.enterText(find.byKey(const Key('pairing.code')), 'ABCDE-23456');
    await t.pump();
    expect(t.widget<ButtonStyleButton>(join).onPressed, isNotNull);
  });

  // 届いたメッセージ (招待コードと写真の鍵の合言葉が入っている)
  const token = 'ABCDE-23456-FGHJK-MNPQR-STUVW-XYZ23-45678';
  const message =
      '「お出かけ手帳」で、行きたい場所をいっしょに貯めよう。\n'
      'https://ode-kake.com/\n\n招待コード：\n$token';

  void mockClipboard(WidgetTester t, String? text) {
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async => call.method == 'Clipboard.getData'
          ? (text == null ? null : {'text': text})
          : null,
    );
    addTearDown(
      () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
  }

  String codeField(WidgetTester t) => t
      .widget<TextField>(find.byKey(const Key('pairing.code')))
      .controller!
      .text;

  testWidgets('貼り付けボタンで、コピーしたメッセージから合言葉だけを欄に入れる', (t) async {
    mockClipboard(t, message);
    await t.pumpWidget(testApp(testOverrides(repo: MemoryAppRepository())));
    await t.pumpAndSettle();
    await chooseJoin(t);
    await t.ensureVisible(find.byKey(const Key('pairing.paste')));
    await t.tap(find.byKey(const Key('pairing.paste')));
    await t.pumpAndSettle();
    expect(codeField(t), token);
  });

  testWidgets('コピーした文に合言葉がなければ、欄は変えずにそう知らせる', (t) async {
    mockClipboard(t, 'よろしくね');
    await t.pumpWidget(testApp(testOverrides(repo: MemoryAppRepository())));
    await t.pumpAndSettle();
    await chooseJoin(t);
    await t.ensureVisible(find.byKey(const Key('pairing.paste')));
    await t.tap(find.byKey(const Key('pairing.paste')));
    await t.pumpAndSettle();
    expect(codeField(t), '');
    expect(
      find.text('コピーした文に招待コードが見つかりませんでした。相手から届いたメッセージをコピーしてから押してください。'),
      findsOneWidget,
    );
  });

  testWidgets('欄にメッセージをまるごと貼っても、合言葉だけにする。打っている途中は触らない', (t) async {
    await t.pumpWidget(testApp(testOverrides(repo: MemoryAppRepository())));
    await t.pumpAndSettle();
    await chooseJoin(t);
    final field = find.byKey(const Key('pairing.code'));
    // 1 行の欄なので、貼った文の改行は消える
    await t.enterText(field, message.replaceAll('\n', ''));
    await t.pump();
    expect(codeField(t), token);
    // 区切りなしで打っているときは、そのまま
    await t.enterText(field, 'abcde23456');
    await t.pump();
    expect(codeField(t), 'abcde23456');
  });

  testWidgets('サーバーにつないでいない版では、参加にはサーバーが要ると出す', (t) async {
    await t.pumpWidget(testApp(testOverrides(repo: MemoryAppRepository())));
    await t.pumpAndSettle();
    await enterName(t);
    await t.enterText(find.byKey(const Key('pairing.code')), 'ABCDE-23456');
    await t.pump();
    await t.ensureVisible(find.byKey(const Key('pairing.join')));
    await t.tap(find.byKey(const Key('pairing.join')));
    await t.pumpAndSettle();
    expect(find.text('この版では、招待コードで参加できません。'), findsOneWidget);
  });

  testWidgets('コードを入れて参加すると、コードと呼び名を送る。失敗したら理由を出す', (t) async {
    final calls = <(String, String)>[];
    final repo = MemoryAppRepository(null, (code, name) async {
      calls.add((code, name));
      throw const PairJoinException(PairJoinError.pairFull);
    });
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    await enterName(t);
    await t.enterText(find.byKey(const Key('pairing.code')), 'abcde-23456');
    await t.pump();
    await t.ensureVisible(find.byKey(const Key('pairing.join')));
    await t.tap(find.byKey(const Key('pairing.join')));
    await t.pumpAndSettle();

    expect(calls, [('ABCDE23456', 'けんた')]);
    expect(find.text('このペアには、すでに2人が参加しています。'), findsOneWidget);
    // 失敗してもペアリングの画面のまま、もう一度押せる
    expect(
      t
          .widget<ButtonStyleButton>(find.byKey(const Key('pairing.join')))
          .onPressed,
      isNotNull,
    );
  });
}
