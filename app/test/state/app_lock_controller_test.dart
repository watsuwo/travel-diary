import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:odekake_techo/data/authenticator.dart';
import 'package:odekake_techo/state/app_lock_controller.dart';

import '../support/fakes.dart';

void main() {
  late DateTime now;
  setUp(() => now = fixedToday);

  (ProviderContainer, AppLockController, MemoryAppLockStore, FakeAuthenticator)
  make({bool enabled = false}) {
    final store = MemoryAppLockStore(enabled);
    final auth = FakeAuthenticator();
    final c = ProviderContainer(
      overrides: testOverrides(
        repo: MemoryAppRepository(seededData()),
        clock: () => now,
        lockStore: store,
        authenticator: auth,
      ),
    );
    addTearDown(c.dispose);
    return (c, c.read(appLockProvider.notifier), store, auth);
  }

  test('オフなら起動してもロックしない', () {
    final (c, _, _, _) = make();
    expect(c.read(appLockProvider).locked, isFalse);
  });

  test('オンなら起動したときにロックしている', () {
    final (c, _, _, _) = make(enabled: true);
    expect(c.read(appLockProvider).enabled, isTrue);
    expect(c.read(appLockProvider).locked, isTrue);
  });

  test('オンにするときは本人確認をして、通れば保存する (すぐにはロックしない)', () async {
    final (c, lock, store, auth) = make();
    expect(await lock.enable(reason: 'オンにする'), EnableResult.enabled);
    expect(auth.calls, 1);
    expect(auth.reasons, ['オンにする']);
    expect(store.enabled, isTrue);
    expect(c.read(appLockProvider).locked, isFalse);
  });

  test('本人確認に失敗したら、オフのまま', () async {
    final (c, lock, store, auth) = make();
    auth.result = AuthResult.failed;
    expect(await lock.enable(reason: 'オンにする'), EnableResult.failed);
    expect(store.enabled, isFalse);
    expect(c.read(appLockProvider).enabled, isFalse);
  });

  test('生体認証もパスコードもない端末では、確認せずにオフのまま', () async {
    final (c, lock, store, auth) = make();
    auth.available = false;
    expect(await lock.enable(reason: 'オンにする'), EnableResult.unavailable);
    expect(auth.calls, 0);
    expect(store.enabled, isFalse);
  });

  test('解除に失敗したらロックしたまま、成功したら解除する', () async {
    final (c, lock, _, auth) = make(enabled: true);
    auth.result = AuthResult.failed;
    expect(await lock.unlock(reason: '解除する'), AuthResult.failed);
    expect(c.read(appLockProvider).locked, isTrue);
    auth.result = AuthResult.success;
    expect(await lock.unlock(reason: '解除する'), AuthResult.success);
    expect(c.read(appLockProvider).locked, isFalse);
  });

  test('端末のパスコードを外していたら、閉じ込めずにロックを外して設定もオフにする', () async {
    final (c, lock, store, auth) = make(enabled: true);
    auth.result = AuthResult.unavailable;
    await lock.unlock(reason: '解除する');
    expect(c.read(appLockProvider).locked, isFalse);
    expect(c.read(appLockProvider).enabled, isFalse);
    expect(store.enabled, isFalse);
  });

  group('裏に回って戻ったとき', () {
    Future<(ProviderContainer, AppLockController)> unlocked() async {
      final (c, lock, _, _) = make(enabled: true);
      await lock.unlock(reason: '解除する');
      return (c, lock);
    }

    test('30 秒以上離れていたらロックする', () async {
      final (c, lock) = await unlocked();
      lock.onLeave();
      now = now.add(AppLockController.grace);
      lock.onReturn();
      expect(c.read(appLockProvider).locked, isTrue);
    });

    test('30 秒より短ければロックしない', () async {
      final (c, lock) = await unlocked();
      lock.onLeave();
      now = now.add(const Duration(seconds: 29));
      lock.onReturn();
      expect(c.read(appLockProvider).locked, isFalse);
    });

    test('離れた時刻は最初に裏に回ったときから数える', () async {
      final (c, lock) = await unlocked();
      lock.onLeave();
      now = now.add(const Duration(seconds: 20));
      lock.onLeave(); // hidden のあとの paused
      now = now.add(const Duration(seconds: 15));
      lock.onReturn();
      expect(c.read(appLockProvider).locked, isTrue);
    });

    test('オフならロックしない', () {
      final (c, lock, _, _) = make();
      lock.onLeave();
      now = now.add(const Duration(minutes: 10));
      lock.onReturn();
      expect(c.read(appLockProvider).locked, isFalse);
    });
  });
}
