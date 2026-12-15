// Firebase につなぐ。つなぐのは、ビルドのときに --dart-define=USE_FIREBASE=true を付けたときだけ
// (付けなければ、これまでどおり端末の中に保存する)。手順は docs/release-flow.md 9.4。
// USE_FIREBASE_EMULATOR=true も付けると、本番ではなく手元の Firebase Local Emulator Suite につなぐ
// (結合テストと同じつなぎ方。動かし方は docs/testing.md)。
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_app_installations/firebase_app_installations.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter_riverpod/misc.dart' show Override;

import '../domain/place_preview.dart';
import '../state/app_controller.dart';
import 'account_service.dart';
import 'auth_service.dart';
import 'event_service.dart';
import 'firebase_account_service.dart';
import 'firebase_event_service.dart';
import 'firestore_app_repository.dart';
import 'notification_service.dart';
import 'photo_key_store.dart';
import 'photo_store.dart';
import 'place_previewer.dart';

/// Firebase につないで使うか。
const useFirebase = bool.fromEnvironment('USE_FIREBASE');

/// 本番ではなく、手元の Firebase Local Emulator Suite につなぐか。USE_FIREBASE と一緒に付ける。
const useFirebaseEmulator = bool.fromEnvironment('USE_FIREBASE_EMULATOR');

/// Cloud Functions を置くリージョン (firebase/functions/src/index.ts と合わせる)。
const functionsRegion = 'asia-northeast1';

/// エミュレーターのプロジェクト ID。demo- で始まる ID は本物のプロジェクトに触れない
/// (firebase/package.json の --project と合わせる)。
const emulatorProjectId = 'demo-odekake';

/// エミュレーターのポート (firebase/firebase.json と合わせる)。
abstract final class EmulatorPorts {
  static const auth = 9099;
  static const firestore = 8080;
  static const storage = 9199;
  static const functions = 5001;
}

/// 端末から見たエミュレーターのホスト。Android のエミュレーターからは 10.0.2.2 が動かしているマシン
/// (debug の AndroidManifest.xml で、このホストへの暗号化しない通信を許している)。
String get emulatorHost => Platform.isAndroid ? '10.0.2.2' : '127.0.0.1';

/// エミュレーターにつなぐときの設定。エミュレーターは API キーやアプリの ID を確かめないので、
/// demo のプロジェクト用の決まった値にする (本番の設定 lib/firebase_options.dart はコミットしないので使わない)。
/// iOS の SDK は値の形だけを確かめるので、形は本物に合わせる
/// (API キーは「AIza」で始まる 39 文字、アプリの ID は「1:番号:ios:16 進」)。
FirebaseOptions get emulatorOptions => FirebaseOptions(
  apiKey: 'AIzaSyDemo0EmulatorOnly0NotARealKey0000',
  appId:
      '1:000000000000:${Platform.isAndroid ? 'android' : 'ios'}:0000000000000000',
  messagingSenderId: '000000000000',
  projectId: emulatorProjectId,
  storageBucket: '$emulatorProjectId.appspot.com',
);

/// [app] の Auth・Firestore・Storage・Functions を、手元のエミュレーターにつなぐ。
/// どれかを使う前に呼ぶ (使ったあとではつなぎ替えられない)。
Future<void> connectToEmulators(FirebaseApp app, {String? host}) async {
  final h = host ?? emulatorHost;
  await FirebaseAuth.instanceFor(app: app)
      .useAuthEmulator(h, EmulatorPorts.auth);
  FirebaseFirestore.instanceFor(app: app)
      .useFirestoreEmulator(h, EmulatorPorts.firestore);
  await FirebaseStorage.instanceFor(app: app)
      .useStorageEmulator(h, EmulatorPorts.storage);
  FirebaseFunctions.instanceFor(
    app: app,
    region: functionsRegion,
  ).useFunctionsEmulator(h, EmulatorPorts.functions);
}

/// App Check を始める。Cloud Functions・Firestore・Storage を呼ぶたびに、本物のアプリからの呼び出しである印
/// (トークン) が付く。サーバーが印を求めるかは、コンソールの「適用」と関数の ENFORCE_APP_CHECK で決める
/// (docs/security.md)。デバッグ版は端末の証明が通らないので、デバッグ用のプロバイダーにする
/// (初回の起動でログに出るデバッグトークンを、コンソールに登録する)。
/// エミュレーターは印を確かめないので、エミュレーターにつなぐときは呼ばない。
Future<void> activateAppCheck(FirebaseApp app) =>
    FirebaseAppCheck.instanceFor(app: app).activate(
      providerAndroid: kDebugMode
          ? const AndroidDebugProvider()
          : const AndroidPlayIntegrityProvider(),
      providerApple: kDebugMode
          ? const AppleDebugProvider()
          : const AppleAppAttestWithDeviceCheckFallbackProvider(),
    );

/// Firestore に保存する置き場所。アプリと結合テストで同じ組み立てを使う
/// (結合テストが、アプリと同じつなぎ方の Cloud Functions の joinPair を通るように)。
FirestoreAppRepository firestoreAppRepository(
  FirebaseApp app, {
  void Function(Object error, StackTrace stack)? onWriteError,
}) {
  final functions = FirebaseFunctions.instanceFor(
    app: app,
    region: functionsRegion,
  );
  return FirestoreAppRepository(
    db: FirebaseFirestore.instanceFor(app: app),
    auth: FirebaseAuthService(FirebaseAuth.instanceFor(app: app)),
    joinPairCall: ({required code, required name}) async {
      await functions.httpsCallable('joinPair').call<Object?>({
        'code': code,
        'name': name,
      });
    },
    onWriteError: onWriteError,
  );
}

/// Firebase を使う置き場所に差し替える。
///
/// プロジェクトの設定は、flutterfire configure が作る android/app/google-services.json と
/// ios/Runner/GoogleService-Info.plist から読む ([options] が null のとき)。
/// それらがないまま USE_FIREBASE=true でビルドすると、ここで例外になる。
Future<List<Override>> firebaseOverrides(
  Directory docs, {
  FirebaseOptions? options,
}) async {
  final app = await Firebase.initializeApp(
    options: options ?? (useFirebaseEmulator ? emulatorOptions : null),
  );
  if (useFirebaseEmulator) {
    await connectToEmulators(app);
  } else {
    await activateAppCheck(app);
  }
  final functions = FirebaseFunctions.instanceFor(region: functionsRegion);
  // 写真の鍵は、この端末のキーチェーン・Keystore にだけ置く (サーバーには置かない)
  final photoKeys = SecurePhotoKeyStore();
  return [
    appRepositoryProvider.overrideWithValue(firestoreAppRepository(app)),
    photoKeyStoreProvider.overrideWithValue(photoKeys),
    photoStoreProvider.overrideWithValue(
      FirebasePhotoStore(docs, FirebaseStorage.instance, photoKeys),
    ),
    notificationServiceProvider.overrideWithValue(
      FirebaseNotificationService(
        messaging: FirebaseMessaging.instance,
        db: FirebaseFirestore.instanceFor(app: app),
        auth: FirebaseAuth.instanceFor(app: app),
        installations: FirebaseInstallations.instanceFor(app: app),
      ),
    ),
    accountServiceProvider.overrideWithValue(
      FirebaseAccountService(
        FirebaseAuth.instance,
        available: platformAccountProviders(),
        // 写真が多いと時間がかかるので、関数の時間の上限 (timeoutSeconds: 300) に合わせて待つ
        deleteAccountCall: () async {
          await functions
              .httpsCallable(
                'deleteAccount',
                options: HttpsCallableOptions(
                  timeout: const Duration(minutes: 5),
                ),
              )
              .call<Object?>();
        },
      ),
    ),
    placePreviewerProvider.overrideWithValue((url) async {
      final res = await functions
          .httpsCallable('fetchPlacePreview')
          .call<Map<Object?, Object?>>({'url': url});
      return PlacePreview.fromJson(res.data);
    }),
    eventServiceProvider.overrideWithValue(
      FirebaseEventService(db: FirebaseFirestore.instanceFor(app: app)),
    ),
  ];
}
