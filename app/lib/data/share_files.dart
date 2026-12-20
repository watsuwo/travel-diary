// ファイルを OS の共有シートで渡す (書き出し)。
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show Rect;
import 'package:share_plus/share_plus.dart';

/// ファイルを OS の共有シートで渡す。origin は iPad で共有シートを出す位置。テストでは差し替える。
final shareFilesProvider =
    Provider<Future<void> Function(List<String> paths, Rect? origin)>(
      (ref) =>
          (paths, origin) => SharePlus.instance.share(
            ShareParams(
              files: [for (final p in paths) XFile(p)],
              sharePositionOrigin: origin,
            ),
          ),
    );

/// 文を OS の共有シートで渡す (招待のメッセージを LINE 以外のアプリで送る)。テストでは差し替える。
final shareTextProvider =
    Provider<Future<void> Function(String text, Rect? origin)>(
      (ref) =>
          (text, origin) => SharePlus.instance.share(
            ShareParams(text: text, sharePositionOrigin: origin),
          ),
    );
