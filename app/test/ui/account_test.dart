// アカウント (Apple・Google) につなぐ・前のアカウントでログインし直す。
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/data/account_service.dart';
import 'package:odekake_techo/domain/models.dart';

import '../support/fakes.dart';

/// 結果を決めておけるアカウント。
class FakeAccountService implements AccountService {
  FakeAccountService({
    this.available = const [AccountProvider.apple, AccountProvider.google],
    this.outcome = LinkOutcome.linked,
  });

  @override
  final List<AccountProvider> available;

  @override
  final links = <AccountLink>[];

  LinkOutcome outcome;
  final calls = <String>[];

  @override
  Future<LinkOutcome> link(AccountProvider provider) async {
    calls.add('link:${provider.name}');
    if (outcome == LinkOutcome.linked) {
      links.add(AccountLink(provider, email: 'saki@example.com'));
    }
    return outcome;
  }

  @override
  Future<LinkOutcome> signInWith(AccountProvider provider) async {
    calls.add('signIn:${provider.name}');
    return outcome;
  }
}

void main() {
  List<Override> overrides(MemoryAppRepository repo, AccountService? a) => [
    ...testOverrides(repo: repo),
    accountServiceProvider.overrideWithValue(a),
  ];

  Future<void> openAccount(WidgetTester t) async {
    await t.tap(find.byTooltip('設定'));
    await t.pumpAndSettle();
    expect(find.text('ゲスト (アプリを消すとデータに戻れません)'), findsOneWidget);
    await t.tap(find.byKey(const Key('settings.account')));
    await t.pumpAndSettle();
  }

  testWidgets('ゲストのアカウントに Google をつなぐと、つないだアカウントが出る', (t) async {
    final account = FakeAccountService();
    await t.pumpWidget(
      testApp(overrides(MemoryAppRepository(seededData()), account)),
    );
    await t.pumpAndSettle();
    await openAccount(t);
    expect(find.textContaining('いまはゲストとして使っています'), findsOneWidget);

    await t.tap(find.byKey(const Key('account.link.google')));
    await t.pumpAndSettle();

    expect(account.calls, ['link:google']);
    expect(find.text('アカウントにつなぎました'), findsOneWidget);
    expect(find.byKey(const Key('account.linked.google')), findsOneWidget);
    expect(find.byKey(const Key('account.link.google')), findsNothing);
    expect(find.byKey(const Key('account.link.apple')), findsOneWidget);
  });

  testWidgets('ほかのデータにつないであるアカウントなら、入れ直してログインするよう知らせる', (t) async {
    final account = FakeAccountService(outcome: LinkOutcome.alreadyInUse);
    await t.pumpWidget(
      testApp(overrides(MemoryAppRepository(seededData()), account)),
    );
    await t.pumpAndSettle();
    await openAccount(t);
    await t.tap(find.byKey(const Key('account.link.apple')));
    await t.pumpAndSettle();

    expect(find.textContaining('ほかのデータにつないであります'), findsOneWidget);
    expect(find.byKey(const Key('account.linked.apple')), findsNothing);
  });

  testWidgets('やめたときは何も出さない', (t) async {
    final account = FakeAccountService(outcome: LinkOutcome.cancelled);
    await t.pumpWidget(
      testApp(overrides(MemoryAppRepository(seededData()), account)),
    );
    await t.pumpAndSettle();
    await openAccount(t);
    await t.tap(find.byKey(const Key('account.link.google')));
    await t.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('最初の画面で前のアカウントでログインすると、データを読み直す', (t) async {
    // 入れ直したばかり (ペアなし)。Firebase の版は、読み直すとログインし直したアカウントの uid で読む
    final repo = _CountingRepository(const AppData(uid: 'fresh'));
    final account = FakeAccountService();
    await t.pumpWidget(testApp(overrides(repo, account)));
    await t.pumpAndSettle();
    expect(repo.watches, 1);

    final restore = find.byKey(const Key('account.restore.google'));
    await t.ensureVisible(restore);
    await t.pumpAndSettle();
    await t.tap(restore);
    await t.pumpAndSettle();

    expect(account.calls, ['signIn:google']);
    expect(repo.watches, 2);
  });

  testWidgets('ログインし直せなかったら、読み直さずに知らせる', (t) async {
    final repo = _CountingRepository(const AppData(uid: 'fresh'));
    final account = FakeAccountService(outcome: LinkOutcome.failed);
    await t.pumpWidget(testApp(overrides(repo, account)));
    await t.pumpAndSettle();
    final restore = find.byKey(const Key('account.restore.apple'));
    await t.ensureVisible(restore);
    await t.pumpAndSettle();
    await t.tap(restore);
    await t.pumpAndSettle();

    expect(repo.watches, 1);
    expect(find.textContaining('ログインできませんでした'), findsOneWidget);
  });

  testWidgets('サーバーにつないでいない版では、アカウントの項目もログインのボタンも出さない', (t) async {
    await t.pumpWidget(
      testApp(overrides(MemoryAppRepository(const AppData(uid: 'x')), null)),
    );
    await t.pumpAndSettle();
    expect(find.byKey(const Key('account.restore.google')), findsNothing);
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
