// テストの共通部分: メモリの中に保存する AppRepository、日付を固定したアプリ。
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/data/app_repository.dart';
import 'package:odekake_techo/data/photo_store.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/state/app_controller.dart';
import 'package:odekake_techo/ui/app.dart';
import 'package:odekake_techo/ui/make_memory_screen.dart';
import 'package:odekake_techo/ui/unpair_screen.dart';

class MemoryAppRepository implements AppRepository {
  MemoryAppRepository([this.data]);

  AppData? data;
  var saves = 0;

  @override
  Future<AppData?> load() async => data;

  @override
  Future<void> save(AppData data) async {
    this.data = data;
    saves++;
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
  required MemoryAppRepository repo,
  DateTime? now,
  Directory? photoRoot,
  List<String> pickedPhotos = const [],
  Directory? exportRoot,
  List<List<String>>? shared,
}) => [
  appRepositoryProvider.overrideWithValue(repo),
  photoStoreProvider.overrideWithValue(
    PhotoStore(photoRoot ?? Directory.systemTemp.createTempSync('photos')),
  ),
  clockProvider.overrideWithValue(() => now ?? fixedToday),
  photoPickerProvider.overrideWithValue(() async => pickedPhotos),
  exportDirectoryProvider.overrideWithValue(
    () async => exportRoot ?? Directory.systemTemp.createTempSync('export'),
  ),
  // 共有シートは開かずに、渡したファイルを shared に記録する
  shareFilesProvider.overrideWithValue(
    (paths, origin) async => shared?.add(paths),
  ),
];

Widget testApp(List<Override> overrides) =>
    ProviderScope(overrides: overrides, child: const OdekakeApp());
