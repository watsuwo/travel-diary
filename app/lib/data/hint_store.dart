// 「あとで」で閉じた案内の記録。端末ごとの設定なので、ふたりで共有する AppData とは分けて持つ。
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract interface class HintStore {
  /// 閉じた案内か。
  bool isDismissed(String hint);

  Future<void> dismiss(String hint);
}

class LocalHintStore implements HintStore {
  LocalHintStore(this._prefs);

  final SharedPreferences _prefs;

  /// 保存のキーの頭。変えると、閉じた案内がまた出る (pr-review 2.2)。
  static const prefix = 'hint.dismissed.v1.';

  @override
  bool isDismissed(String hint) => _prefs.getBool('$prefix$hint') ?? false;

  @override
  Future<void> dismiss(String hint) async {
    await _prefs.setBool('$prefix$hint', true);
  }
}

/// テスト用。
class MemoryHintStore implements HintStore {
  final dismissed = <String>{};

  @override
  bool isDismissed(String hint) => dismissed.contains(hint);

  @override
  Future<void> dismiss(String hint) async => dismissed.add(hint);
}

/// 保存先。main で上書きする。
final hintStoreProvider = Provider<HintStore>(
  (ref) => throw UnimplementedError('main で hintStoreProvider を上書きする'),
);

/// 閉じた案内。閉じたらすぐ画面から消す。
final dismissedHintsProvider = NotifierProvider<DismissedHints, Set<String>>(
  DismissedHints.new,
);

class DismissedHints extends Notifier<Set<String>> {
  @override
  Set<String> build() => {};

  bool isDismissed(String hint) =>
      state.contains(hint) || ref.read(hintStoreProvider).isDismissed(hint);

  Future<void> dismiss(String hint) async {
    state = {...state, hint};
    await ref.read(hintStoreProvider).dismiss(hint);
  }
}
