// アカウント (Apple・Google のログイン)。Firebase につないだ版だけで使う。
// はじめに 00 ログインの画面で Apple・Google のアカウントでログインする (ゲストのログインはない。docs/DESIGN.md「00 ログイン」)。
// アプリを入れ直したり機種を変えたりしても、同じアカウントでログインすればデータに戻れる。
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum AccountProvider { apple, google }

/// ログインしているアカウント。
class const AccountLink(
  final AccountProvider provider, {

  /// 画面に出すメールアドレス (Apple で「メールを非公開」にしたときは中継用のアドレス・なし)。
  final String? email,
});

enum SignInOutcome {
  signedIn,

  /// 自分でやめた。
  cancelled,

  /// 同じメールアドレスで、もう一方のログイン (Apple か Google) を前に使っている。
  otherProvider,

  /// 通信できない・設定の不足など。
  failed,
}

enum DeleteOutcome {
  deleted,

  /// 確かめのログイン (Apple) を自分でやめた。
  cancelled,

  /// 通信できないなど。サーバーの片づけは、やり直すと続きから進む。
  failed,
}

abstract interface class AccountService {
  /// ログインで受け取った名前 (Google のアカウント名など)。ない (Apple で名前を渡さなかった) ときは null。
  /// ペアを作るときの呼び名にする。
  String? get displayName;

  /// この端末で使えるログイン (Apple は iOS だけ)。
  List<AccountProvider> get available;

  /// ログインしているアカウント (Apple・Google)。ログインしていなければ空。
  List<AccountLink> get links;

  /// ログインしている人の uid。ログインした・ログアウトしたときに流れる (はじめにいまの値を流す)。
  /// ログインしていなければ null。
  Stream<String?> get uidChanges;

  /// Apple・Google のアカウントでログインする。前にそのアカウントで使っていれば、そのデータに戻る。
  Future<SignInOutcome> signInWith(AccountProvider provider);

  /// ログアウトする。データは消えない (同じアカウントでログインすると続きから使える)。
  /// 終わると [uidChanges] に null が流れ、00 ログインの画面に戻る。
  Future<void> signOut();

  /// アカウントを削除する (docs/DESIGN.md「アカウントの削除」)。サーバーの片づけは Cloud Functions の deleteAccount。
  /// 消せたらログアウトする ([uidChanges] に null が流れ、00 ログインの画面に戻る)。
  Future<DeleteOutcome> deleteAccount();
}

/// アカウント。Firebase につないでいない版は null (ログインの画面を出さない)。
final accountServiceProvider = Provider<AccountService?>((ref) => null);

/// ログインしている人の uid ([AccountService.uidChanges])。ログインしていなければ null。
/// Firebase につないでいない版はアカウントがないので、ずっと null。
final signedInUidProvider = StreamProvider<String?>(
  (ref) => ref.watch(accountServiceProvider)?.uidChanges ?? Stream.value(null),
);
