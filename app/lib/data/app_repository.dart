// データの読み書き。いまは端末の中 (SharedPreferences) に保存する。
// Firebase のプロジェクトができたら、同じ形の FirestoreAppRepository を作って差し替える (docs/service-design.md)。
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/models.dart';

abstract interface class AppRepository {
  /// 保存したデータ。初めての起動なら null。
  Future<AppData?> load();

  Future<void> save(AppData data);
}

class LocalAppRepository implements AppRepository {
  LocalAppRepository(this._prefs);

  final SharedPreferences _prefs;

  /// 保存のキー。変えると前のデータが読めなくなる (pr-review 2.2)。
  static const key = 'app.v1';

  /// 読めなかった元の文字列の退避先 (消さずに残し、あとで直せるようにする)。
  static const brokenKey = 'app.v1.broken';

  @override
  Future<AppData?> load() async {
    final raw = _prefs.getString(key);
    if (raw == null) return null;
    try {
      return AppData.fromJson(jsonDecode(raw) as Map<String, Object?>);
    } on Object {
      await _prefs.setString(brokenKey, raw);
      rethrow;
    }
  }

  @override
  Future<void> save(AppData data) async {
    await _prefs.setString(key, jsonEncode(data.toJson()));
  }
}
