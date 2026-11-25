// テストの共通部分: メモリの中に保存する AppRepository、日付を固定したアプリ、偽物の本人確認。
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/data/app_lock_store.dart';
import 'package:odekake_techo/data/app_repository.dart';
import 'package:odekake_techo/data/authenticator.dart';
import 'package:odekake_techo/data/photo_store.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/state/app_controller.dart';
import 'package:odekake_techo/state/app_lock_controller.dart';
import 'package:odekake_techo/ui/app.dart';
import 'package:odekake_techo/ui/make_memory_screen.dart';
import 'package:odekake_techo/ui/unpair_screen.dart';

class MemoryAppRepository extends WholeAppRepository {
  MemoryAppRepository([this.data, this.joinPairCall]);

  AppData? data;
  var saves = 0;

  /// 招待コードでの参加を試すときに渡す (渡さなければ、サーバーにつないでいない版と同じ)。
  final Future<void> Function(String code, String myName)? joinPairCall;

  @override
  bool get canJoinByCode => joinPairCall != null;

  @override
  Future<void> joinPair({required String code, required String myName}) =>
      joinPairCall == null
      ? super.joinPair(code: code, myName: myName)
      : joinPairCall!(code, myName);

  @override
  Future<AppData?> load() async => data;

  @override
  Future<void> save(AppData data) async {
    this.data = data;
    saves++;
  }
}

class MemoryAppLockStore implements AppLockStore {
  MemoryAppLockStore([this.enabled = false]);

  bool enabled;

  @override
  bool load() => enabled;

  @override
  Future<void> save(bool enabled) async => this.enabled = enabled;
}

/// 結果を決めておける本人確認。
class FakeAuthenticator implements Authenticator {
  FakeAuthenticator({this.available = true, this.result = AuthResult.success});

  bool available;
  AuthResult result;
  var calls = 0;

  /// 本人確認の画面に出すよう渡された理由 (呼ばれた順)。
  final reasons = <String>[];

  @override
  Future<bool> canAuthenticate() async => available;

  @override
  Future<AuthResult> authenticate(String reason) async {
    calls++;
    reasons.add(reason);
    return result;
  }
}

/// 2024-05-01 (水) 10:00 に固定した時計。
final fixedToday = DateTime(2024, 5, 1, 10);

/// さき (uid: me) が 2024-04-01 から付き合っているペア。partner を付けると 2 人そろう。
AppData seededData({bool withPartner = false}) => AppData(
  uid: 'me',
  pair: Pair(
    id: 'pair',
    members: ['me', if (withPartner) 'you'],
    names: {'me': 'さき', if (withPartner) 'you': 'けんた'},
    startedOn: DateTime(2024, 4, 1),
    inviteCode: 'ABC234',
  ),
);

List<Override> testOverrides({
  required AppRepository repo,
  DateTime? now,
  Directory? photoRoot,
  List<String> pickedPhotos = const [],
  DateTime Function()? clock,
  MemoryAppLockStore? lockStore,
  FakeAuthenticator? authenticator,
  Directory? exportRoot,
  List<List<String>>? shared,
}) => [
  appRepositoryProvider.overrideWithValue(repo),
  photoStoreProvider.overrideWithValue(
    LocalPhotoStore(photoRoot ?? Directory.systemTemp.createTempSync('photos')),
  ),
  clockProvider.overrideWithValue(clock ?? () => now ?? fixedToday),
  photoPickerProvider.overrideWithValue(() async => pickedPhotos),
  appLockStoreProvider.overrideWithValue(lockStore ?? MemoryAppLockStore()),
  authenticatorProvider.overrideWithValue(authenticator ?? FakeAuthenticator()),
  exportDirectoryProvider.overrideWithValue(
    () async => exportRoot ?? Directory.systemTemp.createTempSync('export'),
  ),
  // 共有シートは開かずに、渡したファイルを shared に記録する
  shareFilesProvider.overrideWithValue(
    (paths, origin) async => shared?.add(paths),
  ),
];

/// テストのアプリ。端末 (テストの既定は en-US・CI のエミュレーターも英語) の言語によらず、
/// 既定では日本語で出す。英語の画面を確かめるときは locale に Locale('en') を渡す。
Widget testApp(
  List<Override> overrides, {
  Locale locale = const Locale('ja'),
}) => ProviderScope(
  overrides: overrides,
  child: OdekakeApp(locale: locale),
);
