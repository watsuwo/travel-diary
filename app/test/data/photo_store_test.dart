import 'dart:io';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:odekake_techo/data/photo_store.dart';
import 'package:path/path.dart' as p;

/// 呼ばれないはずの Storage (端末の中だけを触る処理のテストに使う)。
class _UnusedStorage implements FirebaseStorage {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('Storage は使わないはず');
}

void main() {
  test('Storage のパスはペアの下に、1 から数えた番号と小文字の拡張子で置く', () {
    expect(
      storagePhotoPath(
        pairId: 'pair1',
        memoryId: 'm1',
        index: 0,
        source: '/tmp/picked.JPG',
      ),
      'pairs/pair1/memories/m1/1.jpg',
    );
    expect(
      storagePhotoPath(
        pairId: 'pair1',
        memoryId: 'm1',
        index: 2,
        source: '/tmp/noext',
      ),
      'pairs/pair1/memories/m1/3.jpg',
    );
  });

  test('上げるときは画像の Content-Type にする (storage.rules は画像しか受け付けない)', () {
    expect(photoContentType('a/1.jpg'), 'image/jpeg');
    expect(photoContentType('a/1.png'), 'image/png');
    expect(photoContentType('a/1.heic'), 'image/heic');
    expect(photoContentType('a/1.unknown'), 'image/jpeg');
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
      ).deleteLocalCopies(pairId: 'pair1');
      expect(mine.existsSync(), isFalse);
      expect(other.existsSync(), isTrue);
    });
  });
}
