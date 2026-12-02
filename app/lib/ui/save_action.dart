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

/// フォームの下の保存のボタン (予定・思い出・行きたい場所)。高さ 52 の塗りのボタンで、押せないときは薄くなる。
/// 形をここでそろえ、文字の大きさを変えたときの高さや、押せない状態の見た目をまとめて直せるようにする。
class FormSaveButton extends StatelessWidget {
  const FormSaveButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  final String label;

  /// null なら押せない (入力が足りない・保存中)。
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => FilledButton(
    style: FilledButton.styleFrom(
      minimumSize: const Size.fromHeight(52),
      textStyle: Theme.of(context).textTheme.titleMedium
          ?.copyWith(fontWeight: FontWeight.w700),
    ),
    onPressed: onPressed,
    child: Text(label),
  );
}
