// アプリロックの設定の保存先。端末ごとの設定なので、ふたりで共有する AppData (app.v1) とは分けて持つ。
import 'package:shared_preferences/shared_preferences.dart';

abstract interface class AppLockStore {
  /// アプリロックがオンか。保存していなければオフ。
  bool load();

  Future<void> save(bool enabled);
}

class LocalAppLockStore implements AppLockStore {
  LocalAppLockStore(this._prefs);

  final SharedPreferences _prefs;

  /// 保存のキー。変えるとロックの設定が消える (pr-review 2.2)。
  static const key = 'settings.appLock.v1';

  @override
  bool load() => _prefs.getBool(key) ?? false;

  @override
  Future<void> save(bool enabled) async {
    await _prefs.setBool(key, enabled);
  }
}
