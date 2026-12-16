import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:odekake_techo/data/photo_cipher.dart';
import 'package:odekake_techo/data/photo_key_store.dart';
import 'package:odekake_techo/data/photo_store.dart';
import 'package:odekake_techo/domain/photo_key.dart';
import 'package:path/path.dart' as p;

/// メモリだけの Storage。置いたものと、そのときの Content-Type を覚える。
class _FakeStorage implements FirebaseStorage {
  final objects = <String, Uint8List>{};
  final types = <String, String?>{};

  /// この回数だけ、上げるのに失敗する (圏外など)。
  var failures = 0;

  @override
  Reference ref([String? path]) => _FakeRef(this, path!);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

class _FakeRef implements Reference {
  _FakeRef(this._storage, this._path);
  final _FakeStorage _storage;
  final String _path;

  @override
  UploadTask putData(Uint8List data, [SettableMetadata? metadata]) {
    if (_storage.failures > 0) {
      _storage.failures--;
      throw FirebaseException(plugin: 'storage', code: 'retry-limit-exceeded');
    }
    _storage.objects[_path] = data;
    _storage.types[_path] = metadata?.contentType;
    return _FakeUpload();
  }

  @override
  Future<Uint8List?> getData([int maxSize = 10485760]) async =>
      _storage.objects[_path];

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

class _FakeUpload implements UploadTask {
  @override
  Future<R> then<R>(
    FutureOr<R> Function(TaskSnapshot) onValue, {
    Function? onError,
  }) =>
      Future<TaskSnapshot>.error(StateError('スナップショットは使わない'))
          .then(onValue, onError: (_) => onValue(_FakeSnapshot()));

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

class _FakeSnapshot implements TaskSnapshot {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

void main() {
  late Directory root;
  late Directory other; // 相手の端末のアプリのフォルダ
  late _FakeStorage storage;
  late String key;
  final errors = <Object>[];

  setUp(() {
    root = Directory.systemTemp.createTempSync('photo_enc_mine');
    other = Directory.systemTemp.createTempSync('photo_enc_other');
    storage = _FakeStorage();
    key = newPhotoKey();
    errors.clear();
  });
  tearDown(() {
    root.deleteSync(recursive: true);
    other.deleteSync(recursive: true);
  });

  FirebasePhotoStore store(Directory dir, PhotoKeyStore keys) =>
      FirebasePhotoStore(dir, storage, keys, onError: (e, _) => errors.add(e));

  Future<String> importOne(FirebasePhotoStore s, Uint8List bytes) async {
    final source = File(p.join(root.path, 'picked.jpg'))
      ..writeAsBytesSync(bytes);
    final paths = await s.import(
      pairId: 'p1',
      memoryId: 'm1',
      sources: [source.path],
    );
    // import は上げ終わるのを待たないので、上げ直しの処理で、途中のものが終わるまで待つ
    await s.retryUploads();
    return paths.single;
  }

  final plain = Uint8List.fromList(List.generate(3000, (i) => i % 200));

  test('Storage には暗号化したものを上げる。手元には、もとの写真を置く', () async {
    final s = store(root, MemoryPhotoKeyStore({'p1': key}));
    final path = await importOne(s, plain);
    expect(File(p.join(root.path, path)).readAsBytesSync(), plain);
    final uploaded = storage.objects[path]!;
    expect(uploaded, isNot(plain));
    expect(storage.types[path], 'application/octet-stream');
    expect(await PhotoCipher(key).decrypt(uploaded, path: path), plain);
    expect(errors, isEmpty);
  });

  test('鍵がないときは、もとの写真を上げない', () async {
    final s = store(root, MemoryPhotoKeyStore());
    final path = await importOne(s, plain);
    expect(File(p.join(root.path, path)).existsSync(), isTrue);
    expect(storage.objects, isEmpty);
    expect(errors, isNotEmpty);
    expect(errors, everyElement(isA<PhotoKeyMissingException>()));
  });

  test('相手の端末では、同じ鍵で開ける (取ってきて開き、手元に置く)', () async {
    final path = await importOne(
      store(root, MemoryPhotoKeyStore({'p1': key})),
      plain,
    );
    final file = await store(
      other,
      MemoryPhotoKeyStore({'p1': key}),
    ).open(path);
    expect(file.readAsBytesSync(), plain);
    expect(File('${file.path}.part').existsSync(), isFalse);
  });

  test('鍵がないと開けない。ちがう鍵でも開けず、手元に何も残さない', () async {
    final path = await importOne(
      store(root, MemoryPhotoKeyStore({'p1': key})),
      plain,
    );
    await expectLater(
      store(other, MemoryPhotoKeyStore()).open(path),
      throwsA(isA<PhotoKeyMissingException>()),
    );
    await expectLater(
      store(other, MemoryPhotoKeyStore({'p1': newPhotoKey()})).open(path),
      throwsA(isA<PhotoDecryptException>()),
    );
    expect(Directory(p.join(other.path, 'pairs')).existsSync(), isFalse);
  });

  group('上げられなかった写真は、記録しておいて上げ直す', () {
    Future<String> importWithoutWaiting(FirebasePhotoStore s) async {
      final source = File(p.join(root.path, 'picked.jpg'))
        ..writeAsBytesSync(plain);
      final path = (await s.import(
        pairId: 'p1',
        memoryId: 'm1',
        sources: [source.path],
      )).single;
      await s.retryUploads(); // import が始めた分が終わるのを待つ
      return path;
    }

    // 圏外のあいだに写真を足す。import が裏で始めた上げと、importWithoutWaiting の上げ直しは、
    // どちらが先に走るか決まらない。失敗を 1 回だけにすると、2 回目が上がってしまうことがあるので、
    // 待ち終わるまで失敗させ続け、終わったら通信を戻す。
    Future<String> importOffline(FirebasePhotoStore s) async {
      storage.failures = 1 << 30;
      final path = await importWithoutWaiting(s);
      storage.failures = 0;
      return path;
    }

    test('圏外などで失敗しても、次に上げ直すと上がる', () async {
      final s = store(root, MemoryPhotoKeyStore({'p1': key}));
      final path = await importOffline(s);
      expect(storage.objects, isEmpty);
      expect(errors, isNotEmpty);
      await s.retryUploads();
      expect(storage.objects.keys, [path]);
      // 上がったものは記録から外れ、もう上げない
      storage.objects.clear();
      await s.retryUploads();
      expect(storage.objects, isEmpty);
    });

    test('アプリを起動し直しても、記録が残っていて上げ直せる', () async {
      final path = await importOffline(
        store(root, MemoryPhotoKeyStore({'p1': key})),
      );
      expect(storage.objects, isEmpty);
      await store(root, MemoryPhotoKeyStore({'p1': key})).retryUploads();
      expect(storage.objects.keys, [path]);
    });

    test('鍵がなくて上げられなかった写真は、鍵を入れたあとに上がる', () async {
      final keys = MemoryPhotoKeyStore();
      final s = store(root, keys);
      final path = await importWithoutWaiting(s);
      expect(storage.objects, isEmpty);
      await keys.write('p1', key);
      await s.retryUploads();
      expect(
        await PhotoCipher(key).decrypt(storage.objects[path]!, path: path),
        plain,
      );
    });

    test('上がる前に思い出から外した写真・消した思い出の写真は、上げない', () async {
      final s = store(root, MemoryPhotoKeyStore({'p1': key}));
      final path = await importOffline(s);
      await s.deletePhotos(pairId: 'p1', memoryId: 'm1', photos: [path]);
      await s.retryUploads();
      expect(storage.objects, isEmpty);

      await importOffline(s);
      await s.deleteMemory(pairId: 'p1', memoryId: 'm1', photos: const []);
      await s.retryUploads();
      expect(storage.objects, isEmpty);
    });
    test('思い出ごとに、送った枚数と送る枚数を出す。送れなかったら止まっていると出し、送り終わったら消す', () async {
      final s = store(root, MemoryPhotoKeyStore({'p1': key}));
      final seen = <Map<String, PhotoUploadProgress>>[];
      s.uploads.addListener(() => seen.add(s.uploads.value));
      final sources = [
        for (var i = 0; i < 3; i++)
          (File(
            p.join(root.path, 'picked$i.jpg'),
          )..writeAsBytesSync(plain)).path,
      ];
      storage.failures = 1 << 30;
      await s.import(pairId: 'p1', memoryId: 'm1', sources: sources);
      await s.retryUploads();
      expect(s.uploads.value, {
        'm1': const PhotoUploadProgress(done: 0, total: 3, stalled: true),
      });

      storage.failures = 0;
      seen.clear();
      await s.retryUploads();
      expect(s.uploads.value, isEmpty);
      expect(seen, [
        {'m1': const PhotoUploadProgress(done: 0, total: 3)},
        {'m1': const PhotoUploadProgress(done: 1, total: 3)},
        {'m1': const PhotoUploadProgress(done: 2, total: 3)},
        // 送り終わったことを 1 回だけ知らせてから消す
        {'m1': const PhotoUploadProgress(done: 3, total: 3)},
        <String, PhotoUploadProgress>{},
      ]);
      expect(s.pendingPhotos.value, isEmpty);

      // 次に足したときは 0 から数える
      storage.failures = 1 << 30;
      await s.import(
        pairId: 'p1',
        memoryId: 'm1',
        sources: sources.take(1).toList(),
      );
      await s.retryUploads();
      expect(s.uploads.value['m1']?.total, 1);
    });
  });
}
