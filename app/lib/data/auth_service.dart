// ログイン。Firebase につないだ版だけで使う (つないでいない版は、端末で作った uid を使う)。
import 'package:firebase_auth/firebase_auth.dart';

abstract interface class AuthService {
  /// ログインして uid を返す。ログイン済みならそのまま返す。
  Future<String> signIn();
}

/// Firebase Authentication でのログイン。
///
/// はじめは匿名でログインする。匿名のアカウントはアプリを消すと戻せないので、設定の「アカウント」で
/// Apple・Google のアカウントにつなぐ (firebase_account_service.dart。uid とデータはそのまま引き継ぐ)。
class FirebaseAuthService(final FirebaseAuth _auth) implements AuthService {
  @override
  Future<String> signIn() async {
    final current = _auth.currentUser;
    if (current != null) return current.uid;
    final cred = await _auth.signInAnonymously();
    return cred.user!.uid;
  }
}
