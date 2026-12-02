// 思い出の写真の置き場所。選んだ写真をアプリのフォルダに写し、そこからの相対パスで持つ
// (写真ライブラリや一時フォルダを指したままだと、あとで消えることがある)。
// Firebase につないだ版は Cloud Storage にも上げ、相手の端末では Storage から取ってきてアプリのフォルダに置く。
import 'dart:async';
import 'dart:io';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import 'photo_cipher.dart';
import 'photo_key_store.dart';

abstract interface class PhotoStore {
  /// [sources] (選んだ写真のパス) を写し、思い出に保存するパスを返す。
  /// 思い出に写真を足すときは、すでにある写真の名前と重ならないように、[startIndex] (すでにある番号の最大) を渡す。
  Future<List<String>> import({
    required String pairId,
    required String memoryId,
    required List<String> sources,
    int startIndex = 0,
  });

  /// 保存したパスの写真を表示するためのファイル。手元になければ取ってくる。
  Future<File> open(String path);

  /// 思い出から外した写真だけを消す (ほかの写真は残す)。
  Future<void> deletePhotos({
    required String pairId,
    required String memoryId,
    required List<String> photos,
  });

  /// 思い出の写真をすべて消す。
  Future<void> deleteMemory({
    required String pairId,
    required String memoryId,
    required List<String> photos,
  });

  /// この端末に置いたペアの写真をすべて消す (ペア解除のあと、はじめからやり直すとき・30 日たったとき)。
  /// サーバー (Storage) の写真は消さない。そちらは解除から 30 日後に Cloud Functions が消す。
  Future<void> deleteLocalCopies({required String pairId});
}

/// 端末の中だけに置く。パスは `photos/<memoryId>/<n>.<拡張子>`。
class LocalPhotoStore(
  /// アプリのフォルダ (getApplicationDocumentsDirectory)。
  final Directory root,
) implements PhotoStore {
  @override
  Future<List<String>> import({
    required String pairId,
    required String memoryId,
    required List<String> sources,
    int startIndex = 0,
  }) async {
    final dir = Directory(p.join(root.path, 'photos', memoryId));
    await dir.create(recursive: true);
    final result = <String>[];
    for (var i = 0; i < sources.length; i++) {
      final rel = p.join(
        'photos',
        memoryId,
        '${startIndex + i + 1}${_extension(sources[i])}',
      );
      await File(sources[i]).copy(p.join(root.path, rel));
      result.add(rel);
    }
    return result;
  }

  File resolve(String relativePath) => File(p.join(root.path, relativePath));

  @override
  Future<File> open(String path) async => resolve(path);

  @override
  Future<void> deletePhotos({
    required String pairId,
    required String memoryId,
    required List<String> photos,
  }) async {
    // この思い出の置き場所のものだけを消す
    final prefix = p.join('photos', memoryId) + p.separator;
    for (final path in photos) {
      if (!path.startsWith(prefix) || path.contains('..')) continue;
      final f = resolve(path);
      if (await f.exists()) await f.delete();
    }
  }

  @override
  Future<void> deleteMemory({
    required String pairId,
    required String memoryId,
    required List<String> photos,
  }) async {
    final dir = Directory(p.join(root.path, 'photos', memoryId));
    if (await dir.exists()) await dir.delete(recursive: true);
  }

  @override
  Future<void> deleteLocalCopies({required String pairId}) =>
      _deleteDir(Directory(p.join(root.path, 'photos')));
}

Future<void> _deleteDir(Directory dir) async {
  if (await dir.exists()) await dir.delete(recursive: true);
}

/// 拡張子 (小文字、`.` 付き)。なければ `.jpg`。
String _extension(String source) {
  final ext = p.extension(source).toLowerCase();
  return ext.isEmpty ? '.jpg' : ext;
}

/// 思い出の写真の Storage のパス。firebase/storage.rules の `pairs/{pairId}/` の下に置く。
/// アプリのフォルダにも同じ相対パスで置く。
String storagePhotoPath({
  required String pairId,
  required String memoryId,
  required int index,
  required String source,
}) => 'pairs/$pairId/memories/$memoryId/${index + 1}${_extension(source)}';

/// [path] が [storagePhotoPath] の形 (`pairs/<id>/memories/<id>/<名前>`) か。
/// 思い出の photos は相手も書き換えられる値なので、`..` や絶対パスで
/// アプリのフォルダの外や別の場所のファイルを指していないかを、使う前に確かめる。
bool isStoragePhotoPath(String path) {
  final parts = path.split('/');
  return parts.length == 5 &&
      parts[0] == 'pairs' &&
      parts[2] == 'memories' &&
      parts.every(
        (s) => s.isNotEmpty && s != '.' && s != '..' && !s.contains('\\'),
      );
}

/// 思い出の写真のパスとして使えない値。
class InvalidPhotoPathException implements Exception {
  const InvalidPhotoPathException(this.path);
  final String path;
  @override
  String toString() => 'InvalidPhotoPathException: $path';
}

/// 上げるときの Content-Type。写真は端末で暗号化してから上げるので、中身は画像として読めない。
/// storage.rules もこの種類だけを受け付ける。
const encryptedPhotoContentType = 'application/octet-stream';

/// 写真の鍵がこの端末にない (機種変更のあとなど)。鍵を入れるまで、相手の写真は開けず、自分の写真も相手に届かない。
class PhotoKeyMissingException implements Exception {
  const PhotoKeyMissingException(this.pairId);
  final String pairId;
  @override
  String toString() => 'PhotoKeyMissingException: $pairId';
}

/// Cloud Storage にも上げる。アプリのフォルダには Storage と同じパスで置く (キャッシュではなく、消えない場所)。
/// Storage に置くのは、写真の鍵 ([PhotoKeyStore]) で暗号化したものだけ。アプリのフォルダには、もとの写真を置く。
/// 暗号化した写真の大きさの上限 (storage.rules の 10MB と同じ)。
const _maxEncryptedBytes = 10 * 1024 * 1024;

class FirebasePhotoStore implements PhotoStore {
  FirebasePhotoStore(
    this.root,
    this._storage,
    this._keys, {
    void Function(Object error, StackTrace stack)? onError,
  }) : _onError = onError ?? _logError;

  final Directory root;
  final FirebaseStorage _storage;
  final PhotoKeyStore _keys;
  final void Function(Object, StackTrace) _onError;

  static void _logError(Object error, StackTrace stack) {
    debugPrint('Cloud Storage の操作に失敗した: $error');
  }

  File _local(String path) => File(p.join(root.path, path));

  @override
  Future<List<String>> import({
    required String pairId,
    required String memoryId,
    required List<String> sources,
    int startIndex = 0,
  }) async {
    final result = <String>[];
    for (var i = 0; i < sources.length; i++) {
      final path = storagePhotoPath(
        pairId: pairId,
        memoryId: memoryId,
        index: startIndex + i,
        source: sources[i],
      );
      final local = _local(path);
      await local.parent.create(recursive: true);
      await File(sources[i]).copy(local.path);
      // 上げ終わるのを待たない (圏外で画面を止めない)。手元には写してあるので、自分の端末ではすぐ見える
      unawaited(_upload(pairId, path, local).catchError(_onError));
      result.add(path);
    }
    return result;
  }

  /// 暗号化して上げる。鍵がなければ上げない (もとの写真をそのまま上げることはしない)。
  Future<void> _upload(String pairId, String path, File local) async {
    final key = await _keys.read(pairId);
    if (key == null) throw PhotoKeyMissingException(pairId);
    final data = await PhotoCipher(key)
        .encrypt(await local.readAsBytes(), path: path);
    await _storage
        .ref(path)
        .putData(
          data,
          SettableMetadata(contentType: encryptedPhotoContentType),
        );
  }

  @override
  Future<File> open(String path) async {
    if (!isStoragePhotoPath(path)) throw InvalidPhotoPathException(path);
    final local = _local(path);
    if (await local.exists()) return local;
    final pairId = path.split('/')[1];
    final key = await _keys.read(pairId);
    if (key == null) throw PhotoKeyMissingException(pairId);
    final data = await _storage.ref(path).getData(_maxEncryptedBytes);
    if (data == null) throw StateError('写真を取れなかった: $path');
    final plain = await PhotoCipher(key).decrypt(data, path: path);
    await local.parent.create(recursive: true);
    // 途中まで書いたファイルを残さないよう、別の名前に書いてから置き換える (次に開いたときに取り直す)
    final temp = File('${local.path}.part');
    await temp.writeAsBytes(plain, flush: true);
    await temp.rename(local.path);
    return local;
  }

  @override
  Future<void> deletePhotos({
    required String pairId,
    required String memoryId,
    required List<String> photos,
  }) async {
    final prefix = 'pairs/$pairId/memories/$memoryId/';
    for (final path in photos) {
      if (!isStoragePhotoPath(path) || !path.startsWith(prefix)) continue;
      unawaited(_storage.ref(path).delete().catchError(_onError));
      final local = _local(path);
      if (await local.exists()) await local.delete();
    }
  }

  @override
  Future<void> deleteMemory({
    required String pairId,
    required String memoryId,
    required List<String> photos,
  }) async {
    // ほかの思い出の写真を消さないよう、この思い出の置き場所のものだけを消す
    final prefix = 'pairs/$pairId/memories/$memoryId/';
    for (final path in photos) {
      if (!isStoragePhotoPath(path) || !path.startsWith(prefix)) continue;
      unawaited(_storage.ref(path).delete().catchError(_onError));
    }
    final dir = Directory(
      p.join(root.path, 'pairs', pairId, 'memories', memoryId),
    );
    if (await dir.exists()) await dir.delete(recursive: true);
  }

  @override
  Future<void> deleteLocalCopies({required String pairId}) =>
      _deleteDir(Directory(p.join(root.path, 'pairs', pairId)));
}
