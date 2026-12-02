// 写真の鍵を、この端末に置く。ペアごとに 1 つ。サーバーには置かない。
// iPhone はキーチェーン (iCloud キーチェーンで同じ Apple ID の端末に同期する)、Android は Keystore で守る。
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract interface class PhotoKeyStore {
  /// [pairId] の写真の鍵。なければ null。
  Future<String?> read(String pairId);

  Future<void> write(String pairId, String key);

  Future<void> delete(String pairId);
}

/// 端末の安全な置き場所 (キーチェーン・Keystore) に置く。
class SecurePhotoKeyStore implements PhotoKeyStore {
  SecurePhotoKeyStore([FlutterSecureStorage? storage])
    : _storage =
          storage ??
          const FlutterSecureStorage(
            // 機種変更のときに同じ Apple ID の端末へ戻せるよう、iCloud キーチェーンで同期する
            iOptions: IOSOptions(
              accessibility: KeychainAccessibility.first_unlock,
              synchronizable: true,
            ),
          );

  final FlutterSecureStorage _storage;

  String _name(String pairId) => 'odekake.photoKey.$pairId';

  @override
  Future<String?> read(String pairId) => _storage.read(key: _name(pairId));

  @override
  Future<void> write(String pairId, String key) =>
      _storage.write(key: _name(pairId), value: key);

  @override
  Future<void> delete(String pairId) => _storage.delete(key: _name(pairId));
}

/// メモリだけに置く (テストと、写真を上げない版)。
class MemoryPhotoKeyStore implements PhotoKeyStore {
  MemoryPhotoKeyStore([Map<String, String>? initial]) : _keys = {...?initial};

  final Map<String, String> _keys;

  @override
  Future<String?> read(String pairId) async => _keys[pairId];

  @override
  Future<void> write(String pairId, String key) async => _keys[pairId] = key;

  @override
  Future<void> delete(String pairId) async => _keys.remove(pairId);
}
