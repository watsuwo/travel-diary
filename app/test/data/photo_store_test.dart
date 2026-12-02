import 'dart:io';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:odekake_techo/data/photo_key_store.dart';
import 'package:odekake_techo/data/photo_store.dart';
import 'package:path/path.dart' as p;

/// 呼ばれないはずの Storage (端末の中だけを触る処理のテストに使う)。
class _UnusedStorage implements FirebaseStorage {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('Storage は使わないはず');
}

void main() {
  test('Storage のパスはペアの下に、写真ごとの ID と小文字の拡張子で置く (ふたりが同時に足しても重ならない)', () {
    final a = storagePhotoPath(
      pairId: 'pair1',
      memoryId: 'm1',
      source: '/tmp/picked.JPG',
    );
    expect(a, matches(RegExp(r'^pairs/pair1/memories/m1/[a-z0-9]{20}\.jpg$')));
    expect(isStoragePhotoPath(a), isTrue);
    final b = storagePhotoPath(
      pairId: 'pair1',
      memoryId: 'm1',
      source: '/tmp/noext',
    );
    expect(b, matches(RegExp(r'^pairs/pair1/memories/m1/[a-z0-9]{20}\.jpg$')));
    expect(b, isNot(a));
  });

  test(
    'Storage に上げるのは暗号化したものだけなので、Content-Type は画像ではない (storage.rules も同じ)',
    () {
      expect(encryptedPhotoContentType, 'application/octet-stream');
    },
  );

  test('写真のパスは storagePhotoPath の形だけを受け付ける (相手が書いた値でアプリのフォルダの外を指させない)', () {
    expect(isStoragePhotoPath('pairs/pair1/memories/m1/1.jpg'), isTrue);
    for (final bad in [
      '',
      '/etc/passwd',
      '../Library/Preferences/x.plist',
      'pairs/pair1/memories/m1/../../../../Library/x',
      'pairs/pair1/memories/../1.jpg',
      'pairs/pair1/memories/m1/..',
      'pairs/pair1/memories/m1/.',
      'pairs/pair1/memories//1.jpg',
      'pairs/pair1/memories/m1/1.jpg/',
      'pairs/pair1/other/m1/1.jpg',
      'photos/m1/1.jpg',
      r'pairs/pair1/memories/m1/..\..\x',
    ]) {
      expect(isStoragePhotoPath(bad), isFalse, reason: bad);
    }
  });

  group('相手が書いた写真のパス', () {
    late Directory root;
    setUp(() => root = Directory.systemTemp.createTempSync('photos'));
    tearDown(() => root.deleteSync(recursive: true));

    test('形の違うパスは開かない (Storage にも端末のファイルにも触らない)', () async {
      final outside = File(p.join(root.path, 'secret.txt'))
        ..writeAsStringSync('x');
      final store = FirebasePhotoStore(
        root,
        _UnusedStorage(),
        MemoryPhotoKeyStore(),
      );
      await expectLater(
        store.open('pairs/pair1/memories/m1/../../../secret.txt'),
        throwsA(isA<InvalidPhotoPathException>()),
      );
      await expectLater(
        store.open(outside.path),
        throwsA(isA<InvalidPhotoPathException>()),
      );
    });

    test('思い出を消すとき、Storage には触らない (消すのは Cloud Functions)', () async {
      // _UnusedStorage は呼ばれると投げるので、消そうとしないことを確かめられる
      await FirebasePhotoStore(
        root,
        _UnusedStorage(),
        MemoryPhotoKeyStore(),
      ).deleteMemory(
        pairId: 'pair1',
        memoryId: 'm1',
        photos: [
          'pairs/pair1/memories/m2/1.jpg',
          'pairs/pair2/memories/m1/1.jpg',
          'pairs/pair1/memories/m1/../m2/1.jpg',
        ],
      );
    });
  });

  group('ペア解除のあと、端末の写真だけを消す', () {
    late Directory root;
    setUp(() => root = Directory.systemTemp.createTempSync('photos'));
    tearDown(() => root.deleteSync(recursive: true));

    File put(String rel) => File(p.join(root.path, rel))
      ..createSync(recursive: true)
      ..writeAsBytesSync([1]);

    test('端末の中だけの版は photos/ を消す', () async {
      final photo = put('photos/m1/1.jpg');
      await LocalPhotoStore(root).deleteLocalCopies(pairId: 'pair1');
      expect(photo.existsSync(), isFalse);
      // 写真がなくても失敗しない
      await LocalPhotoStore(root).deleteLocalCopies(pairId: 'pair1');
    });

    test('つないだ版はそのペアの手元の写しだけを消し、Storage には触らない', () async {
      final mine = put('pairs/pair1/memories/m1/1.jpg');
      final other = put('pairs/pair2/memories/m2/1.jpg');
      await FirebasePhotoStore(
        root,
        _UnusedStorage(),
        MemoryPhotoKeyStore(),
      ).deleteLocalCopies(pairId: 'pair1');
      expect(mine.existsSync(), isFalse);
      expect(other.existsSync(), isTrue);
    });
  });
}
