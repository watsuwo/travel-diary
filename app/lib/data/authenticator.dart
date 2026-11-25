// 端末の本人確認 (Face ID・指紋・パスコード)。テストでは差し替える。
import 'package:local_auth/local_auth.dart';

enum AuthResult {
  /// 本人だと確かめられた。
  success,

  /// 取り消した・合わなかった・回数の制限にかかった。
  failed,

  /// 端末に生体認証もパスコードもなく、確かめようがない。
  unavailable,
}

abstract interface class Authenticator {
  /// 生体認証かパスコードで本人確認できる端末か。
  Future<bool> canAuthenticate();

  /// 本人確認をする。[reason] は確認の画面に出る説明。
  Future<AuthResult> authenticate(String reason);
}

class LocalAuthAuthenticator implements Authenticator {
  final _auth = LocalAuthentication();

  @override
  Future<bool> canAuthenticate() async {
    try {
      return await _auth.isDeviceSupported();
    } on Object {
      return false;
    }
  }

  @override
  Future<AuthResult> authenticate(String reason) async {
    try {
      // 生体認証が使えないときや合わなかったときに、パスコードで開けるようにする
      final ok = await _auth.authenticate(
        localizedReason: reason,
        persistAcrossBackgrounding: true,
      );
      return ok ? AuthResult.success : AuthResult.failed;
    } on LocalAuthException catch (e) {
      return switch (e.code) {
        // パスコードも設定されていない (あとで端末の設定から外した場合も含む)
        LocalAuthExceptionCode.noCredentialsSet => AuthResult.unavailable,
        _ => AuthResult.failed,
      };
    } on Object {
      return AuthResult.failed;
    }
  }
}
