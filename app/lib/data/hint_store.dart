// 「あとで」で閉じた案内の記録。端末ごとの設定なので、ふたりで共有する AppData とは分けて持つ。
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract interface class HintStore {
  /// 閉じた案内か。
  bool isDismissed(String hint);

  Future<void> dismiss(String hint);

  /// 「あとで」で閉じた回数と、最後に閉じた時刻 (しばらく出さず、何度か閉じたらもう出さない案内)。
  ({int count, DateTime? at}) snoozes(String hint);

  /// 「あとで」で閉じたことを記録する。
  Future<void> snooze(String hint, DateTime at);
}

class LocalHintStore(final SharedPreferences _prefs) implements HintStore {
  /// 保存のキーの頭。変えると、閉じた案内がまた出る (pr-review 2.2)。
  static const prefix = 'hint.dismissed.v1.';

  @override
  bool isDismissed(String hint) => _prefs.getBool('$prefix$hint') ?? false;

  @override
  Future<void> dismiss(String hint) async {
    await _prefs.setBool('$prefix$hint', true);
  }

  /// 「あとで」の記録のキーの頭。変えると、閉じた案内がまた出る (pr-review 2.2)。
  static const snoozePrefix = 'hint.snoozed.v1.';

  @override
  ({int count, DateTime? at}) snoozes(String hint) => (
    count: _prefs.getInt('$snoozePrefix$hint.count') ?? 0,
    at: DateTime.tryParse(_prefs.getString('$snoozePrefix$hint.at') ?? ''),
  );

  @override
  Future<void> snooze(String hint, DateTime at) async {
    await _prefs.setInt('$snoozePrefix$hint.count', snoozes(hint).count + 1);
    await _prefs.setString('$snoozePrefix$hint.at', at.toIso8601String());
  }
}

/// テスト用。
class MemoryHintStore implements HintStore {
  final dismissed = <String>{};

  @override
  bool isDismissed(String hint) => dismissed.contains(hint);

  @override
  Future<void> dismiss(String hint) async => dismissed.add(hint);

  final snoozed = <String, ({int count, DateTime? at})>{};

  @override
  ({int count, DateTime? at}) snoozes(String hint) =>
      snoozed[hint] ?? (count: 0, at: null);

  @override
  Future<void> snooze(String hint, DateTime at) async =>
      snoozed[hint] = (count: snoozes(hint).count + 1, at: at);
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

  /// 「あとで」で閉じてから [days] 日たっていないか、[max] 回閉じたか。
  bool isSnoozed(String hint, DateTime now, {int days = 7, int max = 2}) {
    final (:count, :at) = ref.read(hintStoreProvider).snoozes(hint);
    if (count >= max) return true;
    return at != null && now.difference(at).inDays < days;
  }

  /// 「あとで」で閉じる。
  Future<void> snooze(String hint, DateTime now) async {
    await ref.read(hintStoreProvider).snooze(hint, now);
    state = {...state}; // 出し直す
  }
}
