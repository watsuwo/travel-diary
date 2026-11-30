import 'package:material_ui/material_ui.dart';

import 'l10n.dart';

/// 消すなどの取り消せない操作の確認。消してよければ true。
Future<bool> confirmDelete(BuildContext context, String message) async {
  final l = context.l10n;
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l.commonCancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l.commonConfirmDelete),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// 書きかけのまま閉じてよいかの確認。閉じてよければ true。
Future<bool> confirmDiscard(BuildContext context) async {
  final l = context.l10n;
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l.discardTitle),
      content: Text(l.discardBody),
      actions: [
        TextButton(
          key: const Key('discard.keep'),
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l.discardKeepEditing),
        ),
        TextButton(
          key: const Key('discard.confirm'),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l.discardConfirm),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// 書きかけ ([dirty]) のあいだは、戻る操作 (戻るボタン・スワイプ・外側を押す) を止めて、閉じてよいか聞く。
/// 保存したあとの Navigator.pop は止めない。
class DiscardGuard extends StatelessWidget {
  const DiscardGuard({super.key, required this.dirty, required this.child});

  final bool dirty;
  final Widget child;

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    canPop: !dirty,
    onPopInvokedWithResult: (didPop, _) async {
      if (didPop) return;
      if (await confirmDiscard(context) && context.mounted) {
        Navigator.of(context).pop();
      }
    },
    child: child,
  );
}
