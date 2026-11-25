// ログイン。Firebase につないだ版だけで使う (つないでいない版は、端末で作った uid を使う)。
import 'package:firebase_auth/firebase_auth.dart';

abstract interface class AuthService {
  /// ログインして uid を返す。ログイン済みならそのまま返す。
  Future<String> signIn();
}

/// Firebase Authentication でのログイン。
///
/// いまは匿名ログインだけ。匿名のアカウントはアプリを消すと戻せないので、
/// ストアに出す前に Apple・Google のログイン (設計書「システム構成」) に置き換え、匿名のアカウントをそこへ引き継ぐ。
class FirebaseAuthService implements AuthService {
  FirebaseAuthService(this._auth);

  final FirebaseAuth _auth;

  @override
  Future<String> signIn() async {
    final current = _auth.currentUser;
    if (current != null) return current.uid;
    final cred = await _auth.signInAnonymously();
    return cred.user!.uid;
  }
}
