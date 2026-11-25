// Firebase につなぐ。つなぐのは、ビルドのときに --dart-define=USE_FIREBASE=true を付けたときだけ
// (付けなければ、これまでどおり端末の中に保存する)。手順は docs/release-flow.md 9.4。
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import '../domain/place_preview.dart';
import '../state/app_controller.dart';
import 'account_service.dart';
import 'auth_service.dart';
import 'firebase_account_service.dart';
import 'firestore_app_repository.dart';
import 'photo_store.dart';
import 'place_previewer.dart';

/// Firebase につないで使うか。
const useFirebase = bool.fromEnvironment('USE_FIREBASE');

/// Cloud Functions を置くリージョン (firebase/functions/src/index.ts と合わせる)。
const functionsRegion = 'asia-northeast1';

/// Firebase を使う置き場所に差し替える。
///
/// プロジェクトの設定は、flutterfire configure が作る android/app/google-services.json と
/// ios/Runner/GoogleService-Info.plist から読む ([options] が null のとき)。
/// それらがないまま USE_FIREBASE=true でビルドすると、ここで例外になる。
Future<List<Override>> firebaseOverrides(
  Directory docs, {
  FirebaseOptions? options,
}) async {
  await Firebase.initializeApp(options: options);
  final functions = FirebaseFunctions.instanceFor(region: functionsRegion);
  return [
    appRepositoryProvider.overrideWithValue(
      FirestoreAppRepository(
        db: FirebaseFirestore.instance,
        auth: FirebaseAuthService(FirebaseAuth.instance),
        joinPairCall: ({required code, required name}) async {
          await functions.httpsCallable('joinPair').call<Object?>({
            'code': code,
            'name': name,
          });
        },
      ),
    ),
    photoStoreProvider.overrideWithValue(
      FirebasePhotoStore(docs, FirebaseStorage.instance),
    ),
    accountServiceProvider.overrideWithValue(
      FirebaseAccountService(
        FirebaseAuth.instance,
        available: platformAccountProviders(),
      ),
    ),
    placePreviewerProvider.overrideWithValue((url) async {
      final res = await functions
          .httpsCallable('fetchPlacePreview')
          .call<Map<Object?, Object?>>({'url': url});
      return PlacePreview.fromJson(res.data);
    }),
  ];
}
