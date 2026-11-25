import 'package:flutter_test/flutter_test.dart';
import 'package:odekake_techo/data/app_lock_store.dart';
import 'package:odekake_techo/data/app_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('保存していなければオフ、オンにすると読み戻せる', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    expect(LocalAppLockStore(prefs).load(), isFalse);

    await LocalAppLockStore(prefs).save(true);
    expect(LocalAppLockStore(prefs).load(), isTrue);
    expect(prefs.getBool('settings.appLock.v1'), isTrue);
  });

  test('ふたりで共有するデータ (app.v1) とは別のキーに保存し、そちらには触らない', () async {
    SharedPreferences.setMockInitialValues({LocalAppRepository.key: '{"x":1}'});
    final prefs = await SharedPreferences.getInstance();
    await LocalAppLockStore(prefs).save(true);
    expect(prefs.getString(LocalAppRepository.key), '{"x":1}');
    expect(LocalAppLockStore.key, isNot(LocalAppRepository.key));
  });
}
