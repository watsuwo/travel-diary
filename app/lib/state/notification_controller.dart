// 通知の設定と許可 (docs/DESIGN.md の「通知」)。設定を変えたら、端末に保存してサーバーにも写す。
// アプリロックをオンにしたら、通知に中身を出さないようにサーバーにも伝える。
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/notification_service.dart';
import '../data/notification_settings_store.dart';
import 'app_controller.dart';
import 'app_lock_controller.dart';

class const NotificationState({
  required final NotificationSettings settings,
  final NotificationPermission permission = NotificationPermission.unavailable,
}) {
  NotificationState copyWith({
    NotificationSettings? settings,
    NotificationPermission? permission,
  }) => NotificationState(
    settings: settings ?? this.settings,
    permission: permission ?? this.permission,
  );
}

final notificationsProvider =
    NotifierProvider<NotificationController, NotificationState>(
      NotificationController.new,
    );

class NotificationController extends Notifier<NotificationState> {
  NotificationService get _service => ref.read(notificationServiceProvider);
  NotificationSettingsStore get _store =>
      ref.read(notificationSettingsStoreProvider);

  /// 通知の文の言語 (端末の言語。ホームが開いたときに [start] で受け取る)。
  var _lang = 'ja';

  @override
  NotificationState build() {
    // アプリロックを切り替えたら、中身を出すかをサーバーに伝え直す
    ref.listen(appLockProvider.select((s) => s.enabled), (_, _) => _sync());
    return NotificationState(settings: _store.load());
  }

  /// ホームを開いたときに呼ぶ。許可の状態を読み、この端末と設定をサーバーに登録する。
  Future<void> start({required String lang}) async {
    _lang = lang;
    await refreshPermission();
    await _sync();
  }

  /// 許可の状態を読み直す (端末の設定から戻ってきたときなど)。
  Future<void> refreshPermission() async {
    state = state.copyWith(permission: await _service.permission());
  }

  /// システムの許可のダイアログを出す。許可されたら、この端末を登録する。
  Future<NotificationPermission> requestPermission() async {
    final p = await _service.requestPermission();
    state = state.copyWith(permission: p);
    await _sync();
    return p;
  }

  Future<void> setCategory(NotificationCategory c, {required bool on}) => _save(
    state.settings.copyWith(categories: {...state.settings.categories, c: on}),
  );

  /// 通知を受け取るかを切り替える。オフならこの端末の登録を消し、オンなら (許可をまだ聞いていなければ聞いて) 登録し直す。
  Future<void> setEnabled({required bool on}) async {
    await _save(state.settings.copyWith(enabled: on), sync: false);
    if (!on) return _service.unregister();
    if (state.permission == NotificationPermission.notDetermined) {
      await requestPermission();
    } else {
      await _sync();
    }
  }

  Future<void> setShowContent({required bool on}) =>
      _save(state.settings.copyWith(showContent: on));

  /// ホームの「通知をオンにする？」のカードを「あとで」で閉じる。
  Future<void> dismissPrompt() => _save(
    state.settings.copyWith(
      promptDismissals: state.settings.promptDismissals + 1,
      promptDismissedAt: ref.read(clockProvider)(),
    ),
    sync: false,
  );

  /// ホームのカードを出すか。相手が加わってから、まだ許可を聞いていないときだけ。
  /// 「あとで」で閉じたら 7 日は出さず、2 回閉じたらもう出さない。
  bool shouldShowPrompt({required bool pairComplete}) {
    if (!pairComplete ||
        !state.settings.enabled ||
        state.permission != NotificationPermission.notDetermined) {
      return false;
    }
    final s = state.settings;
    if (s.promptDismissals >= notificationPromptMaxDismissals) return false;
    final at = s.promptDismissedAt;
    return at == null ||
        ref.read(clockProvider)().difference(at).inDays >=
            notificationPromptSnoozeDays;
  }

  Future<void> _save(NotificationSettings next, {bool sync = true}) async {
    state = state.copyWith(settings: next);
    await _store.save(next);
    if (sync) await _sync();
  }

  /// サーバーに登録する。通知を受け取るをオフにしていれば何もしない。
  Future<void> _sync() async {
    if (!state.settings.enabled) return;
    await _service.register(
      (timeZone) => state.settings.toServer(
        lang: _lang,
        timeZone: timeZone,
        appLock: ref.read(appLockProvider).enabled,
      ),
    );
  }
}
