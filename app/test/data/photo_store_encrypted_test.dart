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
    // 上げ終わるのを待たない作りなので、終わるのを少し待つ
    for (var i = 0; i < 50 && storage.objects.isEmpty && errors.isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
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
    expect(errors.single, isA<PhotoKeyMissingException>());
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
}
