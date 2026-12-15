// プッシュ通知 (Cloud Messaging)。許可・端末の登録・押された通知の受け取り。
// 何をいつ送るかは Cloud Functions が決める (firebase/functions/src/notify.ts・docs/DESIGN.md の「通知」)。
// Firebase につないでいない版は [NoNotificationService] (通知は届かない)。
import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_app_installations/firebase_app_installations.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_timezone/flutter_timezone.dart';

/// 通知の許可。
enum NotificationPermission {
  /// まだ聞いていない。
  notDetermined,

  /// 許可された (iOS の「目立たない通知」を含む)。
  granted,

  /// 断られた。端末の設定から変えてもらう。
  denied,

  /// この版では通知を使えない (Firebase につないでいない)。
  unavailable,
}

abstract interface class NotificationService {
  Future<NotificationPermission> permission();

  /// システムの許可のダイアログを出す。ホームのカードか設定で「オンにする」を押したときだけ呼ぶ。
  Future<NotificationPermission> requestPermission();

  /// この端末を通知の届け先として登録し、設定 ([settings]。users/{uid}.notifications の形) をサーバーに写す。
  Future<void> register(
    Map<String, Object?> Function(String timeZone) settings,
  );

  /// 押された通知の行き先 (home・place:{id} など。notify.ts の routeFor)。起動のきっかけになったものも流す。
  Stream<String> get openedRoutes;
}

/// Firebase につないでいない版。通知は届かない。
class NoNotificationService implements NotificationService {
  const NoNotificationService();

  @override
  Future<NotificationPermission> permission() async =>
      NotificationPermission.unavailable;

  @override
  Future<NotificationPermission> requestPermission() async =>
      NotificationPermission.unavailable;

  @override
  Future<void> register(
    Map<String, Object?> Function(String timeZone) settings,
  ) async {}

  @override
  Stream<String> get openedRoutes => const Stream.empty();
}

class FirebaseNotificationService implements NotificationService {
  FirebaseNotificationService({
    required this._messaging,
    required this._db,
    required this._auth,
    required this._installations,
  });

  final FirebaseMessaging _messaging;
  final FirebaseFirestore _db;
  final FirebaseAuth _auth;
  final FirebaseInstallations _installations;
  StreamSubscription<String>? _registered;

  static NotificationPermission _from(AuthorizationStatus s) => switch (s) {
    AuthorizationStatus.authorized ||
    AuthorizationStatus.provisional => NotificationPermission.granted,
    AuthorizationStatus.denied ||
    AuthorizationStatus.deniedPermanently => NotificationPermission.denied,
    AuthorizationStatus.notDetermined => NotificationPermission.notDetermined,
  };

  @override
  Future<NotificationPermission> permission() async =>
      _from((await _messaging.getNotificationSettings()).authorizationStatus);

  @override
  Future<NotificationPermission> requestPermission() async {
    final s = await _messaging.requestPermission();
    // アプリを開いているあいだに届いた通知も出す (iOS)
    await _messaging.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );
    return _from(s.authorizationStatus);
  }

  @override
  Future<void> register(
    Map<String, Object?> Function(String timeZone) settings,
  ) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;
    final String timeZone;
    try {
      timeZone = (await FlutterTimezone.getLocalTimezone()).identifier;
    } on Object {
      return;
    }
    await _db.doc('users/$uid').set({
      'notifications': settings(timeZone),
    }, SetOptions(merge: true));
    if (await permission() != NotificationPermission.granted) return;
    try {
      // 登録が済むと、この端末の Firebase のインストール ID (FID) が届く。サーバーはそこに送る
      _registered ??= _messaging.onRegistered.listen(
        (fid) => _saveDevice(uid, fid),
      );
      await _messaging.register();
      // 前に登録が済んでいる端末では、onRegistered が来ないことがある (iOS は、登録が新しくできたときだけ知らせる)。
      // そのままだと端末がサーバーに書かれず、通知がどこにも届かない。登録が済んだら、ID を読んで書き直す
      await _saveDevice(uid, await _installations.getId());
    } on Object catch (e) {
      // iOS で APNs の設定がまだのときなど。通知が届かないだけなので、ほかは止めない
      debugPrint('通知の登録に失敗した: $e');
    }
  }

  Future<void> _saveDevice(String uid, String fid) =>
      _db.doc('users/$uid/devices/$fid').set({
        'platform': Platform.isIOS ? 'ios' : 'android',
        'updatedAt': FieldValue.serverTimestamp(),
      });

  @override
  Stream<String> get openedRoutes async* {
    final initial = await _messaging.getInitialMessage();
    if (initial?.data['route'] case final String r) yield r;
    yield* FirebaseMessaging.onMessageOpenedApp
        .map((m) => m.data['route'])
        .where((r) => r is String)
        .cast<String>();
  }
}

/// 通知。Firebase につないだ版は main (firebase_setup.dart) で上書きする。テストでは差し替える。
final notificationServiceProvider = Provider<NotificationService>(
  (ref) => const NoNotificationService(),
);
