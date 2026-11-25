// アプリロック: 設定のオン・オフと、いまロックしているか。
// 起動したときと、しばらく (grace) 離れてから戻ったときにロックする。
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/app_lock_store.dart';
import '../data/authenticator.dart';
import 'app_controller.dart';

/// ロックの設定の保存先。main で上書きする (テストでは差し替える)。
final appLockStoreProvider = Provider<AppLockStore>(
  (ref) => throw UnimplementedError('main で appLockStoreProvider を上書きする'),
);

/// 本人確認。テストでは成功・失敗を決めた偽物に差し替える。
final authenticatorProvider = Provider<Authenticator>(
  (ref) => LocalAuthAuthenticator(),
);

final appLockProvider = NotifierProvider<AppLockController, AppLockState>(
  AppLockController.new,
);

class AppLockState {
  const AppLockState({required this.enabled, required this.locked});

  /// 設定でアプリロックをオンにしているか。
  final bool enabled;

  /// いま中身を隠して、解除を待っているか。
  final bool locked;
}

/// 設定をオンにしようとした結果。
enum EnableResult {
  enabled,

  /// 本人確認を取り消した・合わなかった。オフのまま。
  failed,

  /// 端末に生体認証もパスコードもない。オフのまま。
  unavailable,
}

class AppLockController extends Notifier<AppLockState> {
  /// この時間より短く離れて戻ったなら、ロックしない (写真を選ぶ・地図を見るなどで行き来するため)。
  static const grace = Duration(seconds: 30);

  AppLockStore get _store => ref.read(appLockStoreProvider);
  Authenticator get _auth => ref.read(authenticatorProvider);
  DateTime _now() => ref.read(clockProvider)();

  DateTime? _leftAt;
  var _authenticating = false;

  /// 本人確認の画面を出している間か。その間はアプリが裏に回っても離れたとみなさない。
  bool get isAuthenticating => _authenticating;

  @override
  AppLockState build() {
    // 起動したときは、オンならロックから始める
    final enabled = _store.load();
    return AppLockState(enabled: enabled, locked: enabled);
  }

  /// 設定をオンにする。オンにする前に、本人確認ができる端末か・本人かを確かめる
  /// (確かめずにオンにすると、開けなくなるおそれがある)。
  /// [reason] は OS の本人確認の画面に出す理由 (端末の言語に合わせて画面の側で作る)。
  Future<EnableResult> enable({required String reason}) async {
    if (!await _auth.canAuthenticate()) return EnableResult.unavailable;
    switch (await _authenticate(reason)) {
      case AuthResult.success:
        await _store.save(true);
        state = const AppLockState(enabled: true, locked: false);
        return EnableResult.enabled;
      case AuthResult.failed:
        return EnableResult.failed;
      case AuthResult.unavailable:
        return EnableResult.unavailable;
    }
  }

  Future<void> disable() async {
    await _store.save(false);
    _leftAt = null;
    state = const AppLockState(enabled: false, locked: false);
  }

  /// ロックを解除する。失敗したらロックしたまま。[reason] は OS の本人確認の画面に出す理由。
  Future<AuthResult> unlock({required String reason}) async {
    final result = await _authenticate(reason);
    switch (result) {
      case AuthResult.success:
        state = AppLockState(enabled: state.enabled, locked: false);
      case AuthResult.failed:
        break;
      case AuthResult.unavailable:
        // 端末のパスコードを外した (外すにはパスコードが要る)。確かめようがないので、
        // 閉じ込めないようにロックを外して設定もオフにする
        await disable();
    }
    return result;
  }

  Future<AuthResult> _authenticate(String reason) async {
    _authenticating = true;
    try {
      return await _auth.authenticate(reason);
    } finally {
      _authenticating = false;
      _leftAt = null;
    }
  }

  /// アプリが裏に回った。
  void onLeave() {
    if (!state.enabled || state.locked || _authenticating) return;
    _leftAt ??= _now();
  }

  /// アプリが前に戻った。grace 以上離れていたらロックする。
  void onReturn() {
    final leftAt = _leftAt;
    _leftAt = null;
    if (!state.enabled || leftAt == null) return;
    if (_now().difference(leftAt) >= grace) {
      state = const AppLockState(enabled: true, locked: true);
    }
  }
}
