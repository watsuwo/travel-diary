// 思い出の写真の置き場所。選んだ写真をアプリのフォルダに写し、そこからの相対パスで持つ
// (写真ライブラリや一時フォルダを指したままだと、あとで消えることがある)。
// Firebase につないだ版は Cloud Storage にも上げ、相手の端末では Storage から取ってきてアプリのフォルダに置く。
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../domain/ids.dart';
import 'photo_cipher.dart';
import 'photo_key_store.dart';

abstract interface class PhotoStore {
  /// [sources] (選んだ写真のパス) を写し、思い出に保存するパスを返す。
  /// 名前は写真ごとのランダムな ID にする (ふたりが同時に足しても、同じ名前で上書きし合わないように)。
  Future<List<String>> import({
    required String pairId,
    required String memoryId,
    required List<String> sources,
  });

  /// まだサーバーに上げられていない写真を、もう一度上げる (起動したとき・アプリに戻ったとき・鍵を入れたとき)。
  Future<void> retryUploads();

  /// 保存したパスの写真を表示するためのファイル。手元になければ取ってくる。
  Future<File> open(String path);

  /// 思い出から外した写真だけを、この端末から消す (ほかの写真は残す)。
  /// サーバー (Storage) の写真は、思い出の変更がサーバーに届いたあとで Cloud Functions が消す
  /// (変更が断られたときに、思い出が指したままの写真を消してしまわないように)。
  Future<void> deletePhotos({
    required String pairId,
    required String memoryId,
    required List<String> photos,
  });

  /// 思い出の写真を、この端末からすべて消す。サーバーの写真は Cloud Functions が消す。
  Future<void> deleteMemory({
    required String pairId,
    required String memoryId,
    required List<String> photos,
  });

  /// この端末に置いたペアの写真をすべて消す (ペア解除のあと、はじめからやり直すとき・30 日たったとき)。
  /// サーバー (Storage) の写真は消さない。そちらは解除から 30 日後に Cloud Functions が消す。
  Future<void> deleteLocalCopies({required String pairId});
}

/// 端末の中だけに置く。パスは `photos/<memoryId>/<ID>.<拡張子>`。
class LocalPhotoStore(
  /// アプリのフォルダ (getApplicationDocumentsDirectory)。
  final Directory root,
) implements PhotoStore {
  @override
  Future<List<String>> import({
    required String pairId,
    required String memoryId,
    required List<String> sources,
  }) async {
    final dir = Directory(p.join(root.path, 'photos', memoryId));
    await dir.create(recursive: true);
    final result = <String>[];
    for (final source in sources) {
      final rel = p.join('photos', memoryId, '${newId()}${_extension(source)}');
      await File(source).copy(p.join(root.path, rel));
      result.add(rel);
    }
    return result;
  }

  @override
  Future<void> retryUploads() async {}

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
/// 名前は写真ごとのランダムな ID (ふたりが同時に足しても重ならない)。
String storagePhotoPath({
  required String pairId,
  required String memoryId,
  required String source,
}) => 'pairs/$pairId/memories/$memoryId/${newId()}${_extension(source)}';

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

  /// まだ上げていない写真のパスの記録 (アプリのフォルダに置く。アプリを閉じても残る)。
  File get _queueFile => File(p.join(root.path, 'photo_uploads.json'));

  Future<Set<String>> _readQueue() async {
    try {
      final raw = jsonDecode(await _queueFile.readAsString());
      return {if (raw is List) ...raw.whereType<String>()};
    } on Object {
      return {}; // まだない・壊れている
    }
  }

  Future<void> _writeQueue(Set<String> paths) async {
    // 途中まで書いたファイルを残さないよう、別の名前に書いてから置き換える
    final temp = File('${_queueFile.path}.part');
    await temp.writeAsString(jsonEncode([...paths]), flush: true);
    await temp.rename(_queueFile.path);
  }

  /// 記録を読み書きする処理を 1 つずつ走らせる (同時に書き換えて、記録をなくさないように)。
  Future<void> _queueLock = Future.value();
  Future<T> _locked<T>(Future<T> Function() f) {
    final run = _queueLock.then((_) => f());
    _queueLock = run.then((_) {}, onError: (_) {});
    return run;
  }

  Future<void> _enqueue(Iterable<String> paths) =>
      _locked(() async => _writeQueue({...await _readQueue(), ...paths}));

  Future<void> _dequeue(bool Function(String path) test) => _locked(() async {
    final q = await _readQueue();
    final next = {...q.where((path) => !test(path))};
    if (next.length != q.length) await _writeQueue(next);
  });

  /// 上げている途中のもの (同じ写真を同時に 2 回上げない。上げ直すときは、途中のものも終わるまで待つ)。
  final _uploading = <String, Future<void>>{};

  @override
  Future<List<String>> import({
    required String pairId,
    required String memoryId,
    required List<String> sources,
  }) async {
    final result = <String>[];
    for (final source in sources) {
      final path = storagePhotoPath(
        pairId: pairId,
        memoryId: memoryId,
        source: source,
      );
      final local = _local(path);
      await local.parent.create(recursive: true);
      await File(source).copy(local.path);
      result.add(path);
    }
    // 上げる前に記録する。上げ終わる前に圏外になったり、アプリを閉じたりしても、あとで上げ直す
    await _enqueue(result);
    // 上げ終わるのを待たない (圏外で画面を止めない)。手元には写してあるので、自分の端末ではすぐ見える
    unawaited(retryUploads());
    return result;
  }

  @override
  Future<void> retryUploads() async {
    final paths = await _locked(_readQueue);
    await Future.wait([
      for (final path in paths) _uploading[path] ??= _uploadOnce(path),
    ]);
  }

  Future<void> _uploadOnce(String path) async {
    try {
      await _uploadQueued(path);
    } finally {
      // (whenComplete で消すと、消した値 (この Future 自身) を待ってしまい、終わらない)
      _uploading.remove(path);
    }
  }

  Future<void> _uploadQueued(String path) async {
    // 形の違うパス・手元にない写真 (思い出ごと消したなど) は、上げられないので記録から外す
    final local = _local(path);
    if (!isStoragePhotoPath(path) || !await local.exists()) {
      await _dequeue((q) => q == path);
      return;
    }
    try {
      await _upload(path.split('/')[1], path, local);
      await _dequeue((q) => q == path);
    } on Object catch (e, s) {
      // 記録に残し、次の機会 (起動・アプリに戻る・鍵を入れる) に上げ直す
      _onError(e, s);
    }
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
    final targets = {
      for (final path in photos)
        if (isStoragePhotoPath(path) && path.startsWith(prefix)) path,
    };
    await _dequeue(targets.contains);
    for (final path in targets) {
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
    await _dequeue((path) => path.startsWith(prefix));
    final dir = Directory(
      p.join(root.path, 'pairs', pairId, 'memories', memoryId),
    );
    if (await dir.exists()) await dir.delete(recursive: true);
  }

  @override
  Future<void> deleteLocalCopies({required String pairId}) async {
    await _dequeue((path) => path.startsWith('pairs/$pairId/'));
    await _deleteDir(Directory(p.join(root.path, 'pairs', pairId)));
  }
}
