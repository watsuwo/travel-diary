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

/// 1 つの思い出の、送っている写真の進み具合。送り終わった写真は [done]、送る写真の全部は [total]。
/// 思い出に写真を足すたびに [total] が増え、送り終わる (まだ送っていない写真がなくなる) と 0 からやり直す。
class const PhotoUploadProgress({
  required final int done,
  required final int total,

  /// 最後に送ろうとしたとき送れなかった (圏外・鍵がないなど)。次の機会 (起動・アプリに戻る・引っ張る) に送り直す。
  final bool stalled = false,

  /// 送っている途中の写真の、送り終わった割合の和 (1 枚の半分なら 0.5)。線を枚数ではなくデータの量で伸ばすため。
  final double sending = 0,
}) {
  /// まだ送っていない枚数。0 なら送り終わった (送った枚数は [done])。
  int get remaining => total - done;

  /// 線の進み具合 (0〜1)。送っている途中の写真の分も入れる。
  double get fraction =>
      total <= 0 ? 1 : ((done + sending) / total).clamp(0.0, 1.0);

  @override
  bool operator ==(Object other) =>
      other is PhotoUploadProgress &&
      other.done == done &&
      other.total == total &&
      other.stalled == stalled &&
      other.sending == sending;

  @override
  int get hashCode => Object.hash(done, total, stalled, sending);

  @override
  String toString() =>
      'PhotoUploadProgress($done / $total${stalled ? ', stalled' : ''})';
}

abstract interface class PhotoStore {
  /// 思い出ごとの、送っている写真の進み具合 (思い出の ID → 進み具合)。送る写真がない思い出は入らない。
  /// 送り終わったときは、1 回だけ [PhotoUploadProgress.remaining] が 0 のもの (送った枚数) を出してから消す。
  ValueListenable<Map<String, PhotoUploadProgress>> get uploads;

  /// まだ送っていない写真 (パス → 送っている途中なら送り終わった割合、待っているなら null)。
  ValueListenable<Map<String, double?>> get pendingPhotos;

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
  /// 端末の中だけに置くので、送るものはない。
  @override
  ValueListenable<Map<String, PhotoUploadProgress>> get uploads => _noUploads;
  static final _noUploads = ValueNotifier<Map<String, PhotoUploadProgress>>(
    const {},
  );

  @override
  ValueListenable<Map<String, double?>> get pendingPhotos => _noPending;
  static final _noPending = ValueNotifier<Map<String, double?>>(const {});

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
    Set<String> paths;
    try {
      final raw = jsonDecode(await _queueFile.readAsString());
      paths = {if (raw is List) ...raw.whereType<String>()};
    } on Object {
      paths = {}; // まだない・壊れている
    }
    _setQueued(paths);
    return paths;
  }

  Future<void> _writeQueue(Set<String> paths) async {
    // 途中まで書いたファイルを残さないよう、別の名前に書いてから置き換える
    final temp = File('${_queueFile.path}.part');
    await temp.writeAsString(jsonEncode([...paths]), flush: true);
    await temp.rename(_queueFile.path);
    _setQueued(paths);
  }

  // 送っている進み具合 (docs/DESIGN.md「09 思い出の写真: 500 枚まで・送っている進み具合」)。
  // まだ送っていない枚数は記録 (photo_uploads.json) から数え、送り終わった枚数は思い出ごとにここで数える。
  final _uploads = ValueNotifier<Map<String, PhotoUploadProgress>>(const {});

  @override
  ValueListenable<Map<String, PhotoUploadProgress>> get uploads => _uploads;

  /// 記録にある (まだ送っていない) パス。記録を読み書きするたびに写す。
  Set<String> _queued = const {};

  /// 思い出の ID → この回 (送るものがなくなるまで) に送り終わった枚数。
  final _sent = <String, int>{};

  /// 最後に送ろうとして送れなかった写真のある思い出。
  final _stalled = <String>{};

  /// 送っている途中の写真 (パス → 送り終わった割合)。
  final _inFlight = <String, double>{};

  final _pending = ValueNotifier<Map<String, double?>>(const {});

  @override
  ValueListenable<Map<String, double?>> get pendingPhotos => _pending;

  static String? _memoryOf(String path) =>
      isStoragePhotoPath(path) ? path.split('/')[3] : null;

  void _setQueued(Set<String> paths) {
    _queued = paths;
    _publishUploads();
  }

  void _publishUploads() {
    final pending = <String, int>{};
    final sending = <String, double>{};
    for (final path in _queued) {
      if (_memoryOf(path) case final memoryId?) {
        pending.update(memoryId, (n) => n + 1, ifAbsent: () => 1);
        if (_inFlight[path] case final f?) {
          sending.update(memoryId, (n) => n + f, ifAbsent: () => f);
        }
      }
    }
    // 送り終わった思い出は、送った枚数を 1 回だけ出す (「30枚を送りました」のため)。次に足したときは 0 から数える
    final finished = {
      for (final MapEntry(key: id, value: n) in _sent.entries)
        if (!pending.containsKey(id) && n > 0) id: n,
    };
    _sent.removeWhere((id, _) => !pending.containsKey(id));
    _stalled.removeWhere((id) => !pending.containsKey(id));
    final next = {
      for (final MapEntry(key: id, value: n) in finished.entries)
        id: PhotoUploadProgress(done: n, total: n),
      for (final MapEntry(key: id, value: left) in pending.entries)
        id: PhotoUploadProgress(
          done: _sent[id] ?? 0,
          total: (_sent[id] ?? 0) + left,
          stalled: _stalled.contains(id),
          sending: sending[id] ?? 0,
        ),
    };
    if (!mapEquals(next, _uploads.value)) _uploads.value = next;
    // 送り終わった知らせは 1 回だけ。聞いている側に届けたら、すぐ消す
    if (finished.isNotEmpty) {
      _uploads.value = {
        for (final e in next.entries)
          if (!finished.containsKey(e.key)) e.key: e.value,
      };
    }
    final paths = {for (final path in _queued) path: _inFlight[path]};
    if (!mapEquals(paths, _pending.value)) _pending.value = paths;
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
    // 送り直しているあいだは「送っています」に戻す
    _stalled.clear();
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
    final memoryId = _memoryOf(path)!;
    try {
      await _upload(path.split('/')[1], path, local);
      // 送った枚数と記録を一緒に変える (同時に送っている写真の分と、数えずれないように)
      await _locked(() async {
        final q = await _readQueue();
        if (!q.contains(path)) return; // 送っているあいだに思い出から外した
        _sent.update(memoryId, (n) => n + 1, ifAbsent: () => 1);
        await _writeQueue({...q}..remove(path));
      });
    } on Object catch (e, s) {
      // 記録に残し、次の機会 (起動・アプリに戻る・鍵を入れる) に上げ直す
      _stalled.add(memoryId);
      _publishUploads();
      _onError(e, s);
    }
  }

  /// 暗号化して上げる。鍵がなければ上げない (もとの写真をそのまま上げることはしない)。
  Future<void> _upload(String pairId, String path, File local) async {
    final key = await _keys.read(pairId);
    if (key == null) throw PhotoKeyMissingException(pairId);
    _inFlight[path] = 0;
    _publishUploads();
    try {
      final data = await PhotoCipher(key)
          .encrypt(await local.readAsBytes(), path: path);
      final task = _storage
          .ref(path)
          .putData(
            data,
            SettableMetadata(contentType: encryptedPhotoContentType),
          );
      StreamSubscription<TaskSnapshot>? progress;
      try {
        progress = task.snapshotEvents.listen((s) {
          if (s.totalBytes <= 0 || !_inFlight.containsKey(path)) return;
          _inFlight[path] = (s.bytesTransferred / s.totalBytes).clamp(0, 1);
          _publishUploads();
        }, onError: (Object _) {});
      } on Object {
        // 進み具合を出せない (テストの偽物など)。送るのは続ける
      }
      try {
        await task;
      } finally {
        await progress?.cancel();
      }
    } finally {
      _inFlight.remove(path);
    }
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
