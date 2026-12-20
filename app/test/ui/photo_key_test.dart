// 写真の鍵: ペアを作る人の端末で作り、招待のメッセージで相手に渡し、設定で見る・入れる。
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/data/photo_key_store.dart';
import 'package:odekake_techo/domain/ids.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/domain/photo_key.dart';

import '../support/fakes.dart';
import '../support/settings.dart';
import 'pairing_test.dart' show chooseJoin;

void main() {
  final key = newPhotoKey();

  testWidgets('手帳を作ると、写真の鍵ができる (この端末のキーストアにだけ置く)', (t) async {
    final keys = MemoryPhotoKeyStore();
    final repo = MemoryAppRepository();
    await t.pumpWidget(testApp(testOverrides(repo: repo, photoKeys: keys)));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('pairing.name')), 'さき');
    await t.pump();
    await t.ensureVisible(find.byKey(const Key('pairing.birthday')));
    await t.tap(find.byKey(const Key('pairing.birthday')));
    await t.pumpAndSettle();
    await chooseWheelDate(t);
    await t.ensureVisible(find.byKey(const Key('pairing.start')));
    await t.tap(find.byKey(const Key('pairing.start')));
    await t.pumpAndSettle();

    final made = await keys.read(repo.data!.pair!.id);
    expect(made, isNotNull);
    expect(isPhotoKey(made!), isTrue);
    // 鍵はペアの文書 (サーバーに書くもの) には入らない
    expect(repo.data!.pair!.toJson().toString(), isNot(contains(made)));
  });

  testWidgets('招待のメッセージには、招待コードに続けて写真の鍵が入る。カードには鍵を出さない', (t) async {
    final keys = MemoryPhotoKeyStore({'pair': key});
    final repo = MemoryAppRepository(
      seededData().copyWith(
        pair: seededData().pair!.copyWith(
          inviteCode: 'ABCDE23456',
          inviteIssuedAt: DateTime.now(),
        ),
      ),
      (_, _) async {},
    );
    String? copied;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    addTearDown(
      () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await t.pumpWidget(testApp(testOverrides(repo: repo, photoKeys: keys)));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('home.invitePhotoKeyNote')), findsOneWidget);
    expect(find.textContaining(formatPhotoKey(key)), findsNothing);

    // 「コードをコピー」は、メッセージではなく合言葉 (招待コード + 鍵) だけをコピーする
    await t.ensureVisible(find.byKey(const Key('home.inviteCopy')));
    await t.tap(find.byKey(const Key('home.inviteCopy')));
    await t.pumpAndSettle();
    expect(copied, formatInviteToken('ABCDE23456', key));
    expect(find.text('招待コードをコピーしました'), findsOneWidget);

    // カードの 10 文字を押しても、鍵つきでコピーする (10 文字だけにならない)
    copied = null;
    await t.tap(find.byKey(const Key('home.inviteCode')));
    await t.pumpAndSettle();
    expect(copied, formatInviteToken('ABCDE23456', key));
  });

  testWidgets('合言葉で参加すると、サーバーには招待コードだけを送り、鍵はこの端末に置く', (t) async {
    final keys = MemoryPhotoKeyStore();
    final calls = <String>[];
    late MemoryAppRepository repo;
    repo = MemoryAppRepository(null, (code, name) async {
      calls.add(code);
      // 参加すると、相手のペアが届く (Cloud Functions と同じ)
      await repo.createPair(
        Pair(
          id: 'pair',
          members: [repo.data!.uid, 'you'],
          names: {repo.data!.uid: name, 'you': 'さき'},
          inviteCode: 'ABCDE23456',
        ),
      );
    });
    await t.pumpWidget(testApp(testOverrides(repo: repo, photoKeys: keys)));
    await t.pumpAndSettle();
    await chooseJoin(t);
    await t.enterText(find.byKey(const Key('pairing.name')), 'けんた');
    await t.pump();
    await t.ensureVisible(find.byKey(const Key('pairing.birthday')));
    await t.tap(find.byKey(const Key('pairing.birthday')));
    await t.pumpAndSettle();
    await chooseWheelDate(t);
    await t.enterText(
      find.byKey(const Key('pairing.code')),
      formatInviteToken('ABCDE23456', key).toLowerCase(),
    );
    await t.pump();
    await t.ensureVisible(find.byKey(const Key('pairing.join')));
    await t.tap(find.byKey(const Key('pairing.join')));
    await t.pumpAndSettle();

    expect(calls, ['ABCDE23456']);
    expect(await keys.read('pair'), key);
  });

  testWidgets('設定の「写真の鍵」: 鍵があれば見せる。なければ入力して保存できる (形が違えば保存しない)', (t) async {
    final keys = MemoryPhotoKeyStore();
    final repo = MemoryAppRepository(
      seededData(withPartner: true),
      (_, _) async {},
    );
    await t.pumpWidget(testApp(testOverrides(repo: repo, photoKeys: keys)));
    await t.pumpAndSettle();
    await openSettings(t);
    await t.scrollUntilVisible(
      find.byKey(const Key('settings.photoKey')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await t.pumpAndSettle();
    expect(find.text('この端末にありません'), findsOneWidget);
    await tapTile(t, 'settings.photoKey');

    await t.enterText(find.byKey(const Key('photoKey.input')), 'ABC');
    await t.pump();
    await t.tap(find.byKey(const Key('photoKey.save')));
    await t.pumpAndSettle();
    expect(find.text('鍵の形が違います。25文字の鍵を入力してください。'), findsOneWidget);
    expect(await keys.read('pair'), isNull);

    await t.enterText(
      find.byKey(const Key('photoKey.input')),
      formatPhotoKey(key).toLowerCase(),
    );
    await t.pump();
    await t.tap(find.byKey(const Key('photoKey.save')));
    await t.pumpAndSettle();
    expect(await keys.read('pair'), key);
    expect(find.byKey(const Key('photoKey.value')), findsOneWidget);
    expect(find.text(formatPhotoKey(key)), findsOneWidget);
    expect(find.byKey(const Key('photoKey.input')), findsNothing);
  });

  testWidgets('サーバーにつないでいない版では、写真の鍵を出さない', (t) async {
    await t.pumpWidget(
      testApp(
        testOverrides(repo: MemoryAppRepository(seededData(withPartner: true))),
      ),
    );
    await t.pumpAndSettle();
    await openSettings(t);
    expect(find.byKey(const Key('settings.photoKey')), findsNothing);
  });

  test('招待コードの文字だけで鍵を作る (読み間違えやすい文字を使わない)', () {
    for (var i = 0; i < 20; i++) {
      expect(newPhotoKey().split('').every(inviteCodeChars.contains), isTrue);
    }
  });
}
