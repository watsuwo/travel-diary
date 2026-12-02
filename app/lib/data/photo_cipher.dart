// 写真の暗号化。AES-128-GCM。形は「ODK1」(4 バイト) + salt (16 バイト) + nonce (12 バイト) + 暗号文 + 認証タグ (16 バイト)。
// 写真ごとに、写真の鍵 (app/lib/domain/photo_key.dart) と、その写真だけの salt から HKDF-SHA256 で鍵を作る
// (age など、ファイルを暗号化する道具と同じ考え方。1 つの鍵で暗号化する回数に上限がなくなり、nonce が重なっても別の鍵になる)。
// 保存先のパスを認証つきデータ (AAD) に入れるので、暗号化した写真を別のパスに置き換えても開けない。
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

const _magic = [0x4f, 0x44, 0x4b, 0x31]; // ODK1
const _saltLength = 16;
const _nonceLength = 12;
const _macLength = 16;

/// 開けなかった (鍵が違う・壊れている・別のパスのもの)。
class PhotoDecryptException implements Exception {
  const PhotoDecryptException(this.message);
  final String message;
  @override
  String toString() => 'PhotoDecryptException: $message';
}

class PhotoCipher {
  PhotoCipher(this._photoKey);

  final String _photoKey;
  final _aes = AesGcm.with128bits();
  final _random = Random.secure();

  /// 写真ごとの鍵。salt が違えば、鍵も違う。
  Future<SecretKey> _fileKey(List<int> salt) =>
      Hkdf(hmac: Hmac.sha256(), outputLength: 16).deriveKey(
        secretKey: SecretKey(utf8.encode(_photoKey)),
        nonce: salt,
        info: utf8.encode('odekake-photo-v1'),
      );

  List<int> _bytes(int length) =>
      List.generate(length, (_) => _random.nextInt(256));

  /// [plain] を暗号化する。[path] は保存先のパス (開くときにも同じものが要る)。
  Future<Uint8List> encrypt(Uint8List plain, {required String path}) async {
    final salt = _bytes(_saltLength);
    final box = await _aes.encrypt(
      plain,
      secretKey: await _fileKey(salt),
      nonce: _bytes(_nonceLength),
      aad: utf8.encode(path),
    );
    return Uint8List.fromList([
      ..._magic,
      ...salt,
      ...box.nonce,
      ...box.cipherText,
      ...box.mac.bytes,
    ]);
  }

  /// [data] を開く。開けなければ [PhotoDecryptException]。
  Future<Uint8List> decrypt(Uint8List data, {required String path}) async {
    const head = 4 + _saltLength + _nonceLength;
    if (data.length < head + _macLength || !_startsWithMagic(data)) {
      throw const PhotoDecryptException('暗号化した写真の形ではない');
    }
    final salt = data.sublist(_magic.length, _magic.length + _saltLength);
    final nonce = data.sublist(_magic.length + _saltLength, head);
    final cipherText = data.sublist(head, data.length - _macLength);
    final mac = Mac(data.sublist(data.length - _macLength));
    try {
      final plain = await _aes.decrypt(
        SecretBox(cipherText, nonce: nonce, mac: mac),
        secretKey: await _fileKey(salt),
        aad: utf8.encode(path),
      );
      return Uint8List.fromList(plain);
    } on SecretBoxAuthenticationError {
      throw const PhotoDecryptException('鍵が違うか、写真が壊れている');
    }
  }
}

bool _startsWithMagic(Uint8List data) {
  for (var i = 0; i < _magic.length; i++) {
    if (data[i] != _magic[i]) return false;
  }
  return true;
}
