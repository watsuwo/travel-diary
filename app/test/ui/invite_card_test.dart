// ホームの招待カード: サーバーにつないだ版では、招待コードの有効期限を見せ、再発行できる。
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/domain/models.dart';

import '../support/fakes.dart';

AppData _data(DateTime? issued) => AppData(
  uid: 'me',
  pair: Pair(
    id: 'pair',
    members: const ['me'],
    names: const {'me': 'さき'},
    startedOn: DateTime(2024, 4, 1),
    inviteCode: 'ABC234',
    inviteIssuedAt: issued,
  ),
);

/// 招待コードでの参加ができる (サーバーにつないだ版と同じ) 置き場所。
MemoryAppRepository _online(DateTime? issued) =>
    MemoryAppRepository(_data(issued), (_, _) async {});

void main() {
  testWidgets('期限内なら、使える長さを書く (日時は出さない)', (t) async {
    final repo = _online(DateTime.now());
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('home.inviteLifetime')), findsOneWidget);
    expect(find.text('発行から24時間使えます'), findsOneWidget);
    expect(find.byKey(const Key('home.inviteExpired')), findsNothing);
    expect(find.text('LINEで送る'), findsOneWidget);
  });

  testWidgets('期限が切れたら送るボタンを隠し、再発行すると新しいコードになる', (t) async {
    final repo = _online(DateTime.now().subtract(const Duration(days: 8)));
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('home.inviteExpired')), findsOneWidget);
    expect(find.text('LINEで送る'), findsNothing);

    await t.ensureVisible(find.byKey(const Key('home.inviteReissue')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('home.inviteReissue')));
    await t.pumpAndSettle();
    expect(find.text('新しい招待コードを発行しました'), findsOneWidget);
    expect(repo.data!.pair!.inviteCode, isNot('ABC234'));
    expect(find.byKey(const Key('home.inviteExpired')), findsNothing);
    expect(find.text('LINEで送る'), findsOneWidget);
  });

  testWidgets('サーバーにつないでいない版では、期限も再発行も出さない', (t) async {
    final repo = MemoryAppRepository(_data(null));
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('home.inviteCode')), findsOneWidget);
    expect(find.byKey(const Key('home.inviteExpired')), findsNothing);
    expect(find.byKey(const Key('home.inviteReissue')), findsNothing);
    expect(find.text('LINEで送る'), findsOneWidget);
  });

  testWidgets('「ほかのアプリで送る」で、招待のメッセージを共有シートに渡す', (t) async {
    final texts = <String>[];
    final repo = _online(DateTime.now());
    await t.pumpWidget(testApp(testOverrides(repo: repo, sharedTexts: texts)));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('home.inviteShare')));
    await t.tap(find.byKey(const Key('home.inviteShare')));
    await t.pumpAndSettle();
    expect(texts, hasLength(1));
    expect(texts.single, contains('https://ode-kake.com/'));
    expect(texts.single, endsWith('招待コード：\nABC234'));
  });
}
