// 00 ログイン (Apple・Google) と、設定のアカウント・アカウントの削除。
import 'dart:async';

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/data/account_service.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/ui/google_logo.dart';

import 'package:odekake_techo/ui/pairing_screen.dart';

import '../support/fakes.dart';
import 'flow_test.dart' show openTab;
import '../support/finders.dart';

/// 結果を決めておけるアカウント。
class FakeAccountService implements AccountService {
  FakeAccountService({
    this.available = const [AccountProvider.apple, AccountProvider.google],
    this.outcome = SignInOutcome.signedIn,
    bool signedIn = true,
    this.displayName,
  }) : uid = signedIn ? 'saki' : null {
    if (signedIn) {
      links.add(
        const AccountLink(AccountProvider.google, email: 'saki@example.com'),
      );
    }
  }

  @override
  final List<AccountProvider> available;

  @override
  final String? displayName;

  @override
  final links = <AccountLink>[];

  String? uid;
  final _changes = StreamController<String?>.broadcast();

  @override
  Stream<String?> get uidChanges async* {
    yield uid;
    yield* _changes.stream;
  }

  void _setUid(String? value) {
    uid = value;
    _changes.add(value);
  }

  SignInOutcome outcome;
  final calls = <String>[];

  @override
  Future<SignInOutcome> signInWith(AccountProvider provider) async {
    calls.add('signIn:${provider.name}');
    if (outcome == SignInOutcome.signedIn) {
      links.add(AccountLink(provider, email: 'saki@example.com'));
      _setUid('saki');
    }
    return outcome;
  }

  @override
  Future<void> signOut() async {
    calls.add('signOut');
    links.clear();
    _setUid(null);
  }

  DeleteOutcome deleteOutcome = DeleteOutcome.deleted;

  @override
  Future<DeleteOutcome> deleteAccount() async {
    calls.add('delete');
    if (deleteOutcome == DeleteOutcome.deleted) {
      links.clear();
      _setUid(null);
    }
    return deleteOutcome;
  }
}

void main() {
  List<Override> overrides(MemoryAppRepository repo, AccountService? a) => [
    ...testOverrides(repo: repo),
    accountServiceProvider.overrideWithValue(a),
  ];

  testWidgets('ログインしていなければ 00 ログインを出し、データはまだ読まない', (t) async {
    final repo = _CountingRepository(const AppData(uid: 'saki'));
    await t.pumpWidget(
      testApp(overrides(repo, FakeAccountService(signedIn: false))),
    );
    await t.pumpAndSettle();

    expect(find.textContaining('アカウントに保存します'), findsOneWidget);
    expect(find.byKey(const Key('signIn.apple')), findsOneWidget);
    expect(find.byKey(const Key('signIn.google')), findsOneWidget);
    // Google のボタンには、4 色の G を出す (Material のアイコンに G はない)
    expect(
      find.descendant(
        of: find.byKey(const Key('signIn.google')),
        matching: find.byType(GoogleLogo),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('pairing.start')), findsNothing);
    expect(repo.watches, 0);
  });

  testWidgets('ログインで受け取った名前を入れた状態で出し、誕生日を入れるまではじめられない', (t) async {
    final repo = MemoryAppRepository(const AppData(uid: 'saki'));
    await t.pumpWidget(
      testApp(overrides(repo, FakeAccountService(displayName: 'さき'))),
    );
    await t.pumpAndSettle();

    expect(
      t
          .widget<TextField>(find.byKey(const Key('pairing.name')))
          .controller!
          .text,
      'さき',
    );
    expect(find.byKey(const Key('pairing.startedOn')), findsNothing);
    final start = find.byKey(const Key('pairing.start'));
    expect(t.widget<ButtonStyleButton>(start).onPressed, isNull);

    await t.ensureVisible(find.byKey(const Key('pairing.birthday')));
    await t.tap(find.byKey(const Key('pairing.birthday')));
    await t.pumpAndSettle();
    await chooseWheelDate(t);
    await t.tap(start);
    await t.pumpAndSettle();

    final pair = repo.data!.pair!;
    expect(pair.names['saki'], 'さき');
    expect(pair.startedOn, isNull);
    expect(repo.data!.specialDays.single.kind, SpecialDayKind.birthday);
    // 付き合った日を入れていないので、ホームに付き合った日の記念日は出ない
    // 使い方を見てから、ホームに進む
    await t.tap(find.byKey(const Key('intro.start')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('home.hero')), findsOneWidget);
  });

  testWidgets('付き合った日は、設定であとから入れられる', (t) async {
    final repo = MemoryAppRepository(
      const AppData(uid: 'saki').copyWith(
        pair: const Pair(
          id: 'p',
          members: ['saki'],
          names: {'saki': 'さき'},
          inviteCode: 'ABC234',
        ),
      ),
    );
    await t.pumpWidget(testApp(overrides(repo, FakeAccountService())));
    await t.pumpAndSettle();
    expect(find.textContaining('記念日'), findsNothing);

    await openTab(t, '設定');
    await t.pumpAndSettle();
    // 付き合った日と、自分の誕生日 (このデータでは未登録) の 2 つ
    expect(find.text('未設定'), findsNWidgets(2));
    await t.tap(find.text('付き合った日'));
    await t.pumpAndSettle();
    await chooseWheelDate(t);

    expect(repo.data!.pair!.startedOn, DateTime(2024, 5, 1));
  });

  testWidgets('Google でログインすると、データを読んで 01 ペアリングに進む', (t) async {
    final repo = _CountingRepository(const AppData(uid: 'saki'));
    final account = FakeAccountService(signedIn: false);
    await t.pumpWidget(testApp(overrides(repo, account)));
    await t.pumpAndSettle();

    await t.tap(find.byKey(const Key('signIn.google')));
    await t.pumpAndSettle();

    expect(account.calls, ['signIn:google']);
    expect(repo.watches, 1);
    expect(find.byKey(const Key('signIn.google')), findsNothing);
    expect(find.byKey(const Key('pairing.start')), findsOneWidget);
    // 00 ログインで見せた紹介は、01 ペアリングでは出さない
    expect(find.byType(WelcomePanel), findsNothing);
  });

  testWidgets('前のペアがあるアカウントでログインすると、ホームが出る', (t) async {
    final account = FakeAccountService(signedIn: false);
    await t.pumpWidget(
      testApp(overrides(MemoryAppRepository(seededData()), account)),
    );
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('signIn.apple')));
    await t.pumpAndSettle();

    expect(account.calls, ['signIn:apple']);
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets('ログインできなかったら知らせ、00 ログインに残る', (t) async {
    final repo = _CountingRepository(const AppData(uid: 'saki'));
    final account = FakeAccountService(
      signedIn: false,
      outcome: SignInOutcome.failed,
    );
    await t.pumpWidget(testApp(overrides(repo, account)));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('signIn.google')));
    await t.pumpAndSettle();

    expect(find.textContaining('ログインできませんでした'), findsOneWidget);
    expect(find.byKey(const Key('signIn.google')), findsOneWidget);
    expect(repo.watches, 0);
  });

  testWidgets('同じメールアドレスでもう一方のログインを使っていたら、そちらで試すよう知らせる', (t) async {
    final account = FakeAccountService(
      signedIn: false,
      outcome: SignInOutcome.otherProvider,
    );
    await t.pumpWidget(
      testApp(
        overrides(MemoryAppRepository(const AppData(uid: 'saki')), account),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('signIn.google')));
    await t.pumpAndSettle();

    expect(find.textContaining('もう一方のログインで使われています'), findsOneWidget);
  });

  testWidgets('ログインをやめたときは何も出さない', (t) async {
    final account = FakeAccountService(
      signedIn: false,
      outcome: SignInOutcome.cancelled,
    );
    await t.pumpWidget(
      testApp(
        overrides(MemoryAppRepository(const AppData(uid: 'saki')), account),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('signIn.apple')));
    await t.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
    expect(find.byKey(const Key('signIn.apple')), findsOneWidget);
  });

  testWidgets('Apple のログインがない端末 (Android) では、Google だけを出す', (t) async {
    final account = FakeAccountService(
      signedIn: false,
      available: const [AccountProvider.google],
    );
    await t.pumpWidget(
      testApp(
        overrides(MemoryAppRepository(const AppData(uid: 'saki')), account),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byKey(const Key('signIn.apple')), findsNothing);
    expect(find.byKey(const Key('signIn.google')), findsOneWidget);
  });

  Future<void> openAccount(WidgetTester t) async {
    await openTab(t, '設定');
    await t.pumpAndSettle();
    // 下のタブの後ろに隠れないよう、見えるところまで送る
    await t.scrollUntilVisible(
      find.byKey(const Key('settings.account')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('saki@example.com'), findsOneWidget);
    await t.scrollUntilVisible(
      find.byKey(const Key('settings.account')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await t.ensureVisible(find.byKey(const Key('settings.account')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('settings.account')));
    await t.pumpAndSettle();
  }

  testWidgets('ログアウトは、確認のあとで 00 ログインに戻る。やめると何もしない。データは消えない', (t) async {
    final repo = MemoryAppRepository(seededData());
    final account = FakeAccountService();
    await t.pumpWidget(testApp(overrides(repo, account)));
    await t.pumpAndSettle();
    await openTab(t, '設定');
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      find.byKey(const Key('settings.account')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await t.ensureVisible(find.byKey(const Key('settings.account')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('settings.account')));
    await t.pumpAndSettle();

    await t.tap(find.byKey(const Key('account.signOut')));
    await t.pumpAndSettle();
    expect(
      find.text('ログアウトしても、データは消えません。同じアカウントでログインすると、続きから使えます。'),
      findsOneWidget,
    );
    await t.tap(find.text('やめる'));
    await t.pumpAndSettle();
    expect(account.calls, isEmpty);

    await t.tap(find.byKey(const Key('account.signOut')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('account.signOut.confirm')));
    await t.pumpAndSettle();

    expect(account.calls, ['signOut']);
    expect(find.byKey(const Key('signIn.google')), findsOneWidget);
    // 端末のデータは消さない
    expect(repo.data!.pair, isNotNull);
  });

  testWidgets('設定のアカウントに、ログインしているアカウントを出す', (t) async {
    await t.pumpWidget(
      testApp(
        overrides(MemoryAppRepository(seededData()), FakeAccountService()),
      ),
    );
    await t.pumpAndSettle();
    await openAccount(t);

    expect(find.textContaining('このアカウントでログインしています'), findsOneWidget);
    expect(find.byKey(const Key('account.linked.google')), findsOneWidget);
    expect(find.text('saki@example.com'), findsOneWidget);
    expect(find.textContaining('ゲスト'), findsNothing);
  });

  Future<void> openDelete(WidgetTester t) async {
    await openAccount(t);
    final tile = find.byKey(const Key('account.delete'));
    await t.ensureVisible(tile);
    await t.pumpAndSettle();
    await t.tap(tile);
    await t.pumpAndSettle();
  }

  Future<void> submitDelete(WidgetTester t) async {
    final submit = find.byKey(const Key('deleteAccount.submit'));
    await t.ensureVisible(submit);
    await t.pumpAndSettle();
    await t.tap(submit);
    await t.pumpAndSettle();
    expect(findDialogTitle('アカウントを削除しますか？'), findsOneWidget);
    // 消せたら端末の写真も消す (ファイルの読み書きは本物なので runAsync で待つ)
    // (処理中はくるくるが回り続けるので、pumpAndSettle ではなくコマを進める)
    await t.tap(find.byKey(const Key('deleteAccount.confirm')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await t.pumpAndSettle();
  }

  testWidgets('アカウントの削除: 何が起きるかを出し、確認のあとで削除して、00 ログインに戻る', (t) async {
    final repo = _CountingRepository(seededData(withPartner: true));
    final account = FakeAccountService();
    await t.pumpWidget(testApp(overrides(repo, account)));
    await t.pumpAndSettle();
    await openDelete(t);

    expect(find.textContaining('ペアを解除し'), findsOneWidget);
    expect(find.textContaining('すぐに削除します'), findsOneWidget);
    expect(find.textContaining('30日後に削除します'), findsOneWidget);
    expect(find.textContaining('元に戻せません'), findsOneWidget);
    // 削除の前にしておくこと: 機種変更なら写真の鍵を控える・書き出す・相手の写真を保存する
    await t.scrollUntilVisible(
      find.byKey(const Key('deleteAccount.partnerPhotos')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('削除の前に'), findsOneWidget);
    expect(find.text('自分の投稿を書き出す'), findsOneWidget);
    expect(find.text('相手の写真を端末に保存'), findsOneWidget);
    expect(repo.watches, 1);

    await submitDelete(t);

    expect(account.calls, ['delete']);
    expect(find.text('アカウントを削除しました'), findsOneWidget);
    expect(find.byKey(const Key('deleteAccount.submit')), findsNothing);
    // ログアウトしたので 00 ログインに戻る。ログインし直すまで読まない
    expect(find.byKey(const Key('signIn.google')), findsOneWidget);
    expect(repo.watches, 1);
  });

  testWidgets('アカウントの削除: 確認でやめると、何もしない', (t) async {
    final account = FakeAccountService();
    await t.pumpWidget(
      testApp(overrides(MemoryAppRepository(seededData()), account)),
    );
    await t.pumpAndSettle();
    await openDelete(t);
    final submit = find.byKey(const Key('deleteAccount.submit'));
    await t.ensureVisible(submit);
    await t.pumpAndSettle();
    await t.tap(submit);
    await t.pumpAndSettle();
    await t.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.text('やめる')),
    );
    await t.pumpAndSettle();

    expect(account.calls, isEmpty);
    expect(find.byKey(const Key('deleteAccount.submit')), findsOneWidget);
  });

  testWidgets('アカウントの削除: できなかったら知らせ、画面に残って読み直さない', (t) async {
    final repo = _CountingRepository(seededData());
    final account = FakeAccountService()..deleteOutcome = DeleteOutcome.failed;
    await t.pumpWidget(testApp(overrides(repo, account)));
    await t.pumpAndSettle();
    await openDelete(t);
    await submitDelete(t);

    expect(account.calls, ['delete']);
    expect(find.textContaining('削除できませんでした'), findsOneWidget);
    expect(find.byKey(const Key('deleteAccount.submit')), findsOneWidget);
    expect(repo.watches, 1);
  });

  testWidgets('アカウントの削除: 相手がまだ加わっていなければ、解除と相手の投稿のことは書かない', (t) async {
    final account = FakeAccountService();
    await t.pumpWidget(
      testApp(overrides(MemoryAppRepository(seededData()), account)),
    );
    await t.pumpAndSettle();
    await openDelete(t);

    expect(find.textContaining('ペアを解除し'), findsNothing);
    expect(find.textContaining('相手が作ったもの'), findsNothing);
    expect(find.textContaining('すぐに削除します'), findsOneWidget);
  });

  testWidgets('アカウントの削除: Apple でログインしていれば、もう一度ログインすると書く', (t) async {
    final account = FakeAccountService();
    account.links
      ..clear()
      ..add(const AccountLink(AccountProvider.apple));
    await t.pumpWidget(
      testApp(overrides(MemoryAppRepository(seededData()), account)),
    );
    await t.pumpAndSettle();
    await openTab(t, '設定');
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      find.byKey(const Key('settings.account')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await t.ensureVisible(find.byKey(const Key('settings.account')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('settings.account')));
    await t.pumpAndSettle();
    final tile = find.byKey(const Key('account.delete'));
    await t.ensureVisible(tile);
    await t.pumpAndSettle();
    await t.tap(tile);
    await t.pumpAndSettle();

    expect(find.textContaining('Apple でもう一度ログインします'), findsOneWidget);
  });

  testWidgets('サーバーにつないでいない版では、00 ログインを出さずに 01 ペアリングから始める', (t) async {
    await t.pumpWidget(
      testApp(overrides(MemoryAppRepository(const AppData(uid: 'x')), null)),
    );
    await t.pumpAndSettle();
    expect(find.byKey(const Key('signIn.google')), findsNothing);
    expect(find.byKey(const Key('pairing.start')), findsOneWidget);
  });
}

/// データを読み始めた (watch) 回数を数える。
class _CountingRepository extends MemoryAppRepository {
  _CountingRepository(super.data);

  var watches = 0;

  @override
  Stream<AppData> watch() {
    watches++;
    return super.watch();
  }
}
