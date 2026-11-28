// Firebase Authentication でのアカウント (Apple・Google)。account_service.dart の Firebase の版。
// Apple は iOS の標準のログイン (Firebase の AppleAuthProvider)、Google は google_sign_in で ID トークンを取り、
// Firebase の資格情報にして、匿名のアカウントにつなぐ (linkWithCredential) かログインし直す。
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'account_service.dart';

/// Google のログインの「サーバーのクライアント ID」(Firebase が作ったウェブのクライアント)。
/// Android はこれがないと ID トークンを出さない。android/app/google-services.json の client_type 3 と同じ。秘密ではない。
const googleServerClientId =
    '77091809642-jv1dbojqr4vbgag7s5thie6tau7tktbs.apps.googleusercontent.com';

class FirebaseAccountService implements AccountService {
  FirebaseAccountService(
    this._auth, {
    required this.available,
    required this._deleteAccountCall,
  });

  final FirebaseAuth _auth;

  /// Cloud Functions の deleteAccount を呼ぶ。
  final Future<void> Function() _deleteAccountCall;

  @override
  final List<AccountProvider> available;

  Future<void>? _googleReady;

  static const _providerIds = {
    'apple.com': AccountProvider.apple,
    'google.com': AccountProvider.google,
  };

  @override
  List<AccountLink> get links => [
    for (final info in _auth.currentUser?.providerData ?? const <UserInfo>[])
      if (_providerIds[info.providerId] case final p?)
        AccountLink(p, email: info.email),
  ];

  @override
  Future<LinkOutcome> link(AccountProvider provider) => _run(() async {
    final user = _auth.currentUser;
    if (user == null) return LinkOutcome.failed;
    switch (provider) {
      case AccountProvider.apple:
        await user.linkWithProvider(AppleAuthProvider());
      case AccountProvider.google:
        final cred = await _googleCredential();
        if (cred == null) return LinkOutcome.cancelled;
        await user.linkWithCredential(cred);
    }
    return LinkOutcome.linked;
  });

  @override
  Future<LinkOutcome> signInWith(AccountProvider provider) => _run(() async {
    switch (provider) {
      case AccountProvider.apple:
        await _auth.signInWithProvider(AppleAuthProvider());
      case AccountProvider.google:
        final cred = await _googleCredential();
        if (cred == null) return LinkOutcome.cancelled;
        await _auth.signInWithCredential(cred);
    }
    return LinkOutcome.linked;
  });

  /// Apple をつないでいれば、もう一度 Apple でログインしてもらい (本人の確かめ)、Apple のトークンを取り消す
  /// (App Store の決まり。Sign in with Apple を使うアプリは、アカウントの削除で取り消す)。
  /// Android では Apple でログインし直せないので取り消さない (platformAccountProviders)。
  /// 取り消しは、Firebase のアカウントがあるうちに行う (deleteAccount のあとでは呼べない)。
  @override
  Future<DeleteOutcome> deleteAccount() async {
    final user = _auth.currentUser;
    if (user == null) return DeleteOutcome.failed;
    try {
      final apple = links.any((a) => a.provider == AccountProvider.apple);
      if (apple && available.contains(AccountProvider.apple)) {
        final cred = await user.reauthenticateWithProvider(AppleAuthProvider());
        final code = cred.additionalUserInfo?.authorizationCode;
        if (code != null) await _auth.revokeTokenWithAuthorizationCode(code);
      }
      await _deleteAccountCall();
    } on FirebaseAuthException catch (e) {
      debugPrint('account delete: ${e.code} ${e.message}');
      return e.code.contains('cancel')
          ? DeleteOutcome.cancelled
          : DeleteOutcome.failed;
    } on Exception catch (e) {
      debugPrint('account delete: $e');
      return DeleteOutcome.failed;
    }
    // サーバーのアカウントはもうないので、ログアウトの失敗は気にしない
    try {
      if (_googleReady != null) await GoogleSignIn.instance.signOut();
      await _auth.signOut();
    } on Exception catch (e) {
      debugPrint('account sign out: $e');
    }
    return DeleteOutcome.deleted;
  }

  /// Google でログインして、Firebase の資格情報にする。やめたら null。
  Future<AuthCredential?> _googleCredential() async {
    final google = GoogleSignIn.instance;
    await (_googleReady ??= google.initialize(
      serverClientId: googleServerClientId,
    ));
    try {
      final account = await google.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) return null;
      return GoogleAuthProvider.credential(idToken: idToken);
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      rethrow;
    }
  }

  /// 失敗を [LinkOutcome] にする。
  static Future<LinkOutcome> _run(Future<LinkOutcome> Function() f) async {
    try {
      return await f();
    } on FirebaseAuthException catch (e) {
      debugPrint('account: ${e.code} ${e.message}');
      return switch (e.code) {
        'credential-already-in-use' ||
        'email-already-in-use' ||
        'account-exists-with-different-credential' => LinkOutcome.alreadyInUse,
        'provider-already-linked' => LinkOutcome.linked,
        final code when code.contains('cancel') => LinkOutcome.cancelled,
        _ => LinkOutcome.failed,
      };
    } on Exception catch (e) {
      debugPrint('account: $e');
      return LinkOutcome.failed;
    }
  }
}

/// この端末で使えるログイン。Apple のログインは iOS だけ
/// (Android で使うには Apple の Services ID と鍵を Firebase に入れる要がある。まだ入れていない)。
List<AccountProvider> platformAccountProviders() => [
  if (Platform.isIOS) AccountProvider.apple,
  AccountProvider.google,
];
