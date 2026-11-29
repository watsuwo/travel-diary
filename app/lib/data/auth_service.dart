// ログイン。Firebase につないだ版だけで使う (つないでいない版は、端末で作った uid を使う)。
import 'package:firebase_auth/firebase_auth.dart';

abstract interface class AuthService {
  /// ログインしている人の uid を返す。ログインしていなければ [NotSignedInException]。
  Future<String> signIn();
}

/// ログインしていない (00 ログインの画面で Apple・Google でログインする前)。
class NotSignedInException implements Exception {
  const NotSignedInException();

  @override
  String toString() => 'NotSignedInException';
}

/// Firebase Authentication でのログイン。
///
/// ゲスト (匿名) のログインはしない。00 ログインの画面で、Apple・Google のアカウントでログインしてから読む
/// (firebase_account_service.dart。docs/DESIGN.md「00 ログイン」)。
class FirebaseAuthService(final FirebaseAuth _auth) implements AuthService {
  @override
  Future<String> signIn() async {
    final current = _auth.currentUser;
    if (current == null) throw const NotSignedInException();
    return current.uid;
  }
}
