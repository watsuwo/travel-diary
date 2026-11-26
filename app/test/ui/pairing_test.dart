import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/data/app_repository.dart';

import '../support/fakes.dart';

void main() {
  Future<void> enterName(WidgetTester t) async {
    await t.enterText(find.byKey(const Key('pairing.name')), 'けんた');
    await t.pump();
    // 参加のボタンは画面の下のほうにあるので、見えるところまで送る
    await t.ensureVisible(find.byKey(const Key('pairing.join')));
    await t.pumpAndSettle();
  }

  testWidgets('招待コードで参加は、呼び名を入れるまで押せない', (t) async {
    await t.pumpWidget(testApp(testOverrides(repo: MemoryAppRepository())));
    await t.pumpAndSettle();
    final join = find.byKey(const Key('pairing.join'));
    expect(t.widget<ButtonStyleButton>(join).onPressed, isNull);
    await enterName(t);
    expect(t.widget<ButtonStyleButton>(join).onPressed, isNotNull);
  });

  testWidgets('サーバーにつないでいない版では、参加にはサーバーが要ると出す', (t) async {
    await t.pumpWidget(testApp(testOverrides(repo: MemoryAppRepository())));
    await t.pumpAndSettle();
    await enterName(t);
    await t.tap(find.byKey(const Key('pairing.join')));
    await t.pumpAndSettle();
    expect(find.text('招待コードでの参加は、サーバーにつないだ版で使えます。'), findsOneWidget);
    expect(find.byKey(const Key('pairing.code')), findsNothing);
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
    await t.tap(find.byKey(const Key('pairing.join')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('pairing.code')), 'abc234');
    await t.tap(find.byKey(const Key('pairing.code.submit')));
    await t.pumpAndSettle();

    expect(calls, [('abc234', 'けんた')]);
    expect(find.text('このペアは、もう 2 人そろっています。'), findsOneWidget);
    // 失敗してもペアリングの画面のまま、もう一度押せる
    expect(
      t
          .widget<ButtonStyleButton>(find.byKey(const Key('pairing.join')))
          .onPressed,
      isNotNull,
    );
  });
}
