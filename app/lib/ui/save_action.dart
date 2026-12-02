import 'package:material_ui/material_ui.dart';

import 'l10n.dart';

/// 保存の処理 [save] を走らせる。うまくいけば true。
/// 失敗したら画面の下で知らせて false を返す (呼んだ画面は閉じず、保存のボタンをもう一度押せるようにする)。
Future<bool> trySave(BuildContext context, Future<void> Function() save) async {
  final messenger = ScaffoldMessenger.of(context);
  final message = context.l10n.saveFailed;
  try {
    await save();
    return true;
  } on Object catch (e, s) {
    debugPrint('保存に失敗した: $e\n$s');
    messenger.showSnackBar(SnackBar(content: Text(message)));
    return false;
  }
}
