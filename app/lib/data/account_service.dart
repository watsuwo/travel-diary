// アカウント (Apple・Google のログイン)。Firebase につないだ版だけで使う。
// はじめは匿名でログインし、あとから Apple・Google のアカウントにつなぐ (匿名の uid とデータはそのまま引き継ぐ)。
// つないでおけば、アプリを入れ直したり機種を変えたりしても、同じアカウントでログインしてデータに戻れる。
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum AccountProvider { apple, google }

/// つないだアカウント。
class const AccountLink(
  final AccountProvider provider, {

  /// 画面に出すメールアドレス (Apple で「メールを非公開」にしたときは中継用のアドレス・なし)。
  final String? email,
});

enum LinkOutcome {
  linked,

  /// 自分でやめた。
  cancelled,

  /// そのアカウントは、ほかのデータ (前に入れたときのアカウントなど) につないである。
  alreadyInUse,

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
  /// この端末で使えるログイン (Apple は iOS だけ)。
  List<AccountProvider> get available;

  /// いまのアカウントにつないであるもの。なければ匿名のまま (アプリを消すとデータに戻れない)。
  List<AccountLink> get links;

  /// いまのアカウント (匿名) に、Apple・Google のアカウントをつなぐ。uid とデータはそのまま。
  Future<LinkOutcome> link(AccountProvider provider);

  /// 前につないだアカウントでログインし直す (入れ直した・機種を変えたとき)。
  /// いまの匿名のアカウントからは離れる。ログインできたら true。
  Future<LinkOutcome> signInWith(AccountProvider provider);

  /// アカウントを削除する (docs/DESIGN.md「アカウントの削除」)。サーバーの片づけは Cloud Functions の deleteAccount。
  /// 消せたらログアウトする。次に読むときは、新しいゲストとしてログインし直す。
  Future<DeleteOutcome> deleteAccount();
}

/// アカウント。Firebase につないでいない版は null (ログインの画面を出さない)。
final accountServiceProvider = Provider<AccountService?>((ref) => null);
