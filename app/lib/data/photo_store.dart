// 思い出の写真の置き場所。選んだ写真をアプリのフォルダに写し、そこからの相対パスで持つ
// (写真ライブラリや一時フォルダを指したままだと、あとで消えることがある)。
import 'dart:io';

import 'package:path/path.dart' as p;

class PhotoStore {
  PhotoStore(this.root);

  /// アプリのフォルダ (getApplicationDocumentsDirectory)。
  final Directory root;

  /// sources を `photos/<memoryId>/` に写し、相対パスを返す。
  Future<List<String>> import(String memoryId, List<String> sources) async {
    final dir = Directory(p.join(root.path, 'photos', memoryId));
    await dir.create(recursive: true);
    final result = <String>[];
    for (var i = 0; i < sources.length; i++) {
      final ext = p.extension(sources[i]).toLowerCase();
      final rel = p.join(
        'photos',
        memoryId,
        '${i + 1}${ext.isEmpty ? '.jpg' : ext}',
      );
      await File(sources[i]).copy(p.join(root.path, rel));
      result.add(rel);
    }
    return result;
  }

  File resolve(String relativePath) => File(p.join(root.path, relativePath));

  Future<void> deleteMemory(String memoryId) async {
    final dir = Directory(p.join(root.path, 'photos', memoryId));
    if (await dir.exists()) await dir.delete(recursive: true);
  }

  /// 思い出の写真をすべて消す (ペア解除後に、はじめからやり直すとき・30 日たったとき)。
  Future<void> deleteAll() async {
    final dir = Directory(p.join(root.path, 'photos'));
    if (await dir.exists()) await dir.delete(recursive: true);
  }
}
