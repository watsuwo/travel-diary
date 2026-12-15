// 端末の写真ライブラリから、その日の写真を探す (思い出にするときの候補)。iOS だけ。
// Android は、写真ライブラリ全体を読む許可が Google Play の決まりで使いにくいので、写真選びの画面を使う
// (docs/DESIGN.md の「08 思い出にする: その日の写真の候補」)。見つけた写真は端末の外に送らない。
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:photo_manager/photo_manager.dart';

import '../domain/models.dart';
import '../domain/photo_candidates.dart';

/// 写真ライブラリの許可。
enum PhotoAccess {
  /// すべての写真 (または、選んだ写真だけ) を読める。
  granted,

  /// 断られた。端末の設定から変えてもらう。
  denied,
}

abstract interface class PhotoLibrary {
  /// この端末で候補を出せるか (iOS だけ)。
  bool get supported;

  /// 許可を求める (まだなら、システムのダイアログを出す)。
  Future<PhotoAccess> requestAccess();

  /// [day] (端末の時刻のその日) に撮った写真。
  Future<List<PhotoCandidate>> photosOn(DateTime day);

  /// 候補に並べる小さい画像。
  Future<Uint8List?> thumbnail(String id);

  /// 思い出に残すときに写す、写真のファイルのパス。取り出せなければ null。
  Future<String?> filePath(String id);

  Future<void> openSettings();

  /// 写真のファイルを、端末の写真ライブラリに保存する。
  /// [takenAt] を写真の日時にする (保存した日の写真として、今日の写真のあいだに並ばないように)。
  Future<PhotoSaveResult> saveImage(String path, {DateTime? takenAt});
}

/// 写真の保存の結果。
enum PhotoSaveResult { saved, denied, failed }

class DevicePhotoLibrary implements PhotoLibrary {
  final _assets = <String, AssetEntity>{};

  @override
  bool get supported => Platform.isIOS;

  @override
  Future<PhotoAccess> requestAccess() async {
    final s = await PhotoManager.requestPermissionExtend(
      requestOption: const PermissionRequestOption(
        iosAccessLevel: IosAccessLevel.readWrite,
      ),
    );
    // 「選んだ写真だけ」(limited) でも、その中から候補を出す
    return s.hasAccess ? PhotoAccess.granted : PhotoAccess.denied;
  }

  @override
  Future<List<PhotoCandidate>> photosOn(DateTime day) async {
    final start = dateOnly(day);
    final filter = FilterOptionGroup(
      createTimeCond: DateTimeCond(
        min: start,
        max: DateTime(start.year, start.month, start.day + 1),
      ),
    );
    final paths = await PhotoManager.getAssetPathList(
      type: RequestType.image,
      onlyAll: true,
      filterOption: filter,
    );
    if (paths.isEmpty) return const [];
    final all = paths.first;
    final assets = await all.getAssetListRange(
      start: 0,
      end: await all.assetCountAsync,
    );
    return [
      for (final a in assets)
        PhotoCandidate(
          id: (_assets[a.id] = a).id,
          takenAt: a.createDateTime,
          location: PlaceLocation.tryParse(
            // 位置のない写真は 0, 0 になる
            a.latitude == 0 && a.longitude == 0 ? null : a.latitude,
            a.longitude,
          ),
        ),
    ];
  }

  @override
  Future<Uint8List?> thumbnail(String id) async =>
      _assets[id]?.thumbnailDataWithSize(const ThumbnailSize.square(300));

  @override
  Future<String?> filePath(String id) async => (await _assets[id]?.file)?.path;

  @override
  Future<void> openSettings() => PhotoManager.openSetting();

  @override
  Future<PhotoSaveResult> saveImage(String path, {DateTime? takenAt}) async {
    final access = await PhotoManager.requestPermissionExtend(
      requestOption: const PermissionRequestOption(
        iosAccessLevel: IosAccessLevel.addOnly,
      ),
    );
    if (!access.hasAccess && access != PermissionState.limited) {
      return PhotoSaveResult.denied;
    }
    try {
      await PhotoManager.editor.saveImageWithPath(
        path,
        title: p.basename(path),
        creationDate: takenAt,
      );
      return PhotoSaveResult.saved;
    } on Object {
      return PhotoSaveResult.failed;
    }
  }
}

/// 写真ライブラリ。テストでは差し替える。
final photoLibraryProvider = Provider<PhotoLibrary>(
  (ref) => DevicePhotoLibrary(),
);
