// 通知の届け先の登録 (FirebaseNotificationService.register が呼ぶ FirebaseMessaging.register) を有効にする、
// iOS・Android の設定があることを確かめる。
//
// FID (Firebase のインストール ID) で登録する API は、この設定がないと失敗する (Android は「API disabled」)。
// 失敗は通知の登録の中で握りつぶすので、端末が users/{uid}/devices に書かれず、通知がどこにも届かない
// (2026-12-18 に、エミュレーターと Cloud Messaging の本物の設定で再現した)。偽物の SDK では分からないので、ファイルを読んで確かめる。
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Android の manifest で、FID の登録を有効にしている', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    expect(
      manifest,
      matches(
        RegExp(
          r'android:name="firebase_messaging_installation_id_enabled"\s+android:value="true"',
        ),
      ),
    );
  });

  test('iOS の Info.plist で、FID の登録を有効にしている', () {
    final plist = File('ios/Runner/Info.plist').readAsStringSync();
    expect(
      plist,
      matches(
        RegExp(r'<key>FirebaseMessagingInstallationIdEnabled</key>\s*<true/>'),
      ),
    );
  });
}
