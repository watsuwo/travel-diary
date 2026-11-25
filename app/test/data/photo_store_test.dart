import 'package:flutter_test/flutter_test.dart';
import 'package:odekake_techo/data/photo_store.dart';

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
}
