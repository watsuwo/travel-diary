import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:odekake_techo/data/photo_cipher.dart';
import 'package:odekake_techo/domain/photo_key.dart';

void main() {
  final plain = Uint8List.fromList(List.generate(5000, (i) => i % 251));
  const path = 'pairs/p1/memories/m1/1.jpg';

  test('暗号化して開くと、もとに戻る。暗号化したものは中身が見えない', () async {
    final cipher = PhotoCipher(newPhotoKey());
    final data = await cipher.encrypt(plain, path: path);
    expect(data.length, plain.length + 4 + 12 + 16);
    expect(data.sublist(0, 4), [0x4f, 0x44, 0x4b, 0x31]);
    expect(data.sublist(16, 116), isNot(plain.sublist(0, 100)));
    expect(await cipher.decrypt(data, path: path), plain);
  });

  test('毎回ちがう nonce で暗号化する', () async {
    final cipher = PhotoCipher(newPhotoKey());
    expect(
      await cipher.encrypt(plain, path: path),
      isNot(await cipher.encrypt(plain, path: path)),
    );
  });

  test('ちがう鍵・ちがうパス・書き換えられたものは開けない', () async {
    final key = newPhotoKey();
    final data = await PhotoCipher(key).encrypt(plain, path: path);
    await expectLater(
      PhotoCipher(newPhotoKey()).decrypt(data, path: path),
      throwsA(isA<PhotoDecryptException>()),
    );
    await expectLater(
      PhotoCipher(key).decrypt(data, path: 'pairs/p1/memories/m1/2.jpg'),
      throwsA(isA<PhotoDecryptException>()),
    );
    final tampered = Uint8List.fromList(data)..[40] ^= 1;
    await expectLater(
      PhotoCipher(key).decrypt(tampered, path: path),
      throwsA(isA<PhotoDecryptException>()),
    );
  });

  test('暗号化していない写真・短すぎるものは開けない', () async {
    final cipher = PhotoCipher(newPhotoKey());
    await expectLater(
      cipher.decrypt(plain, path: path),
      throwsA(isA<PhotoDecryptException>()),
    );
    await expectLater(
      cipher.decrypt(Uint8List(3), path: path),
      throwsA(isA<PhotoDecryptException>()),
    );
  });
}
