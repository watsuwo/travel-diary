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
