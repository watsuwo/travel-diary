// アプリロック: 設定でオンにする・起動時と戻ったときのロック画面・解除。
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/data/authenticator.dart';

import '../support/fakes.dart';
import 'flow_test.dart' show openTab;

Future<void> setLifecycle(
  WidgetTester t,
  List<AppLifecycleState> states,
) async {
  for (final s in states) {
    t.binding.handleAppLifecycleStateChanged(s);
    await t.pump();
  }
}

const toBackground = [
  AppLifecycleState.inactive,
  AppLifecycleState.hidden,
  AppLifecycleState.paused,
];
const toForeground = [
  AppLifecycleState.hidden,
  AppLifecycleState.inactive,
  AppLifecycleState.resumed,
];

void main() {
  final home = find.byKey(const Key('home.hero'));
  final lockScreen = find.byKey(const Key('lock.screen'));
  final unlockButton = find.byKey(const Key('lock.unlock'));

  testWidgets('設定でオンにすると本人確認をして、端末に保存する', (t) async {
    final store = MemoryAppLockStore();
    final auth = FakeAuthenticator();
    await t.pumpWidget(
      testApp(
        testOverrides(
          repo: MemoryAppRepository(seededData()),
          lockStore: store,
          authenticator: auth,
        ),
      ),
    );
    await t.pumpAndSettle();
    await openTab(t, '設定');
    await t.pumpAndSettle();

    final tile = find.byKey(const Key('settings.appLock'));
    // 設定の下のほうの行は、スクロールするまで作られない
    await t.scrollUntilVisible(
      tile,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await t.pumpAndSettle();
    await t.tap(tile);
    await t.pumpAndSettle();
    expect(auth.calls, 1);
    expect(store.enabled, isTrue);
    expect(
      t
          .widget<Switch>(
            find.descendant(of: tile, matching: find.byType(Switch)),
          )
          .value,
      isTrue,
    );
    expect(find.text('アプリロックをオンにしました'), findsOneWidget);
    // オンにした直後はロックしない
    expect(lockScreen, findsNothing);

    await t.tap(tile);
    await t.pumpAndSettle();
    expect(store.enabled, isFalse);
  });

  testWidgets('生体認証もパスコードもない端末では、説明を出してオフのまま', (t) async {
    final store = MemoryAppLockStore();
    await t.pumpWidget(
      testApp(
        testOverrides(
          repo: MemoryAppRepository(seededData()),
          lockStore: store,
          authenticator: FakeAuthenticator(available: false),
        ),
      ),
    );
    await t.pumpAndSettle();
    await openTab(t, '設定');
    await t.pumpAndSettle();
    final tile = find.byKey(const Key('settings.appLock'));
    // 設定の下のほうの行は、スクロールするまで作られない
    await t.scrollUntilVisible(
      tile,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await t.pumpAndSettle();
    await t.tap(tile);
    await t.pumpAndSettle();

    expect(find.text('アプリロックを使えません'), findsOneWidget);
    await t.tap(find.text('OK'));
    await t.pumpAndSettle();
    expect(store.enabled, isFalse);
    expect(
      t
          .widget<Switch>(
            find.descendant(of: tile, matching: find.byType(Switch)),
          )
          .value,
      isFalse,
    );
  });

  testWidgets('オンなら起動したときにロック画面で中身を隠し、解除すると出る', (t) async {
    final auth = FakeAuthenticator();
    await t.pumpWidget(
      testApp(
        testOverrides(
          repo: MemoryAppRepository(seededData()),
          lockStore: MemoryAppLockStore(true),
          authenticator: auth,
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(lockScreen, findsOneWidget);
    expect(home, findsNothing);
    expect(auth.calls, 0);

    await t.tap(unlockButton);
    await t.pumpAndSettle();
    expect(auth.calls, 1);
    expect(lockScreen, findsNothing);
    expect(home, findsOneWidget);
  });

  testWidgets('解除に失敗したらロックしたまま', (t) async {
    final auth = FakeAuthenticator(result: AuthResult.failed);
    await t.pumpWidget(
      testApp(
        testOverrides(
          repo: MemoryAppRepository(seededData()),
          lockStore: MemoryAppLockStore(true),
          authenticator: auth,
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(unlockButton);
    await t.pumpAndSettle();

    expect(lockScreen, findsOneWidget);
    expect(home, findsNothing);
    expect(find.text('解除できませんでした。もう一度試してください。'), findsOneWidget);

    // もう一度押して通れば解除する
    auth.result = AuthResult.success;
    await t.tap(unlockButton);
    await t.pumpAndSettle();
    expect(home, findsOneWidget);
  });

  testWidgets('30 秒以上ほかのアプリにいて戻るとロックし、短ければロックしない', (t) async {
    var now = fixedToday;
    await t.pumpWidget(
      testApp(
        testOverrides(
          repo: MemoryAppRepository(seededData()),
          clock: () => now,
          lockStore: MemoryAppLockStore(true),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(unlockButton);
    await t.pumpAndSettle();
    expect(home, findsOneWidget);

    // 裏に回る間は、アプリの切り替え画面に映らないよう覆う
    await setLifecycle(t, toBackground);
    expect(find.byKey(const Key('lock.cover')), findsOneWidget);
    now = now.add(const Duration(seconds: 10));
    await setLifecycle(t, toForeground);
    expect(find.byKey(const Key('lock.cover')), findsNothing);
    expect(lockScreen, findsNothing);
    expect(home, findsOneWidget);

    await setLifecycle(t, toBackground);
    now = now.add(const Duration(seconds: 31));
    await setLifecycle(t, toForeground);
    expect(lockScreen, findsOneWidget);
    expect(home, findsNothing);
  });

  testWidgets('オフなら裏に回っても覆わず、戻ってもロックしない', (t) async {
    var now = fixedToday;
    await t.pumpWidget(
      testApp(
        testOverrides(
          repo: MemoryAppRepository(seededData()),
          clock: () => now,
        ),
      ),
    );
    await t.pumpAndSettle();
    await setLifecycle(t, toBackground);
    expect(find.byKey(const Key('lock.cover')), findsNothing);
    now = now.add(const Duration(minutes: 5));
    await setLifecycle(t, toForeground);
    expect(lockScreen, findsNothing);
    expect(home, findsOneWidget);
  });
}
