import 'package:material_ui/material_ui.dart';

import 'l10n.dart';

/// 確認のダイアログ (docs/DESIGN.md「ダイアログ」)。見出し → 説明 → ボタンの形にそろえる。
/// ボタンは、やめる方を灰色の文字、進める方を塗りにする。取り消せない操作 ([destructive]) は赤で塗る。
/// 進めるなら true。
Future<bool> showConfirmDialog(
  BuildContext context, {
  String? title,
  String? body,
  required String cancelLabel,
  required String confirmLabel,
  bool destructive = false,
  Key? cancelKey,
  Key? confirmKey,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) {
      final scheme = Theme.of(context).colorScheme;
      return AlertDialog(
        title: title == null ? null : Text(title),
        content: body == null ? null : Text(body),
        actions: [
          TextButton(
            key: cancelKey,
            style: TextButton.styleFrom(
              foregroundColor: scheme.onSurfaceVariant,
            ),
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(cancelLabel),
          ),
          FilledButton(
            key: confirmKey,
            style: destructive
                ? FilledButton.styleFrom(
                    backgroundColor: scheme.error,
                    foregroundColor: scheme.onError,
                  )
                : null,
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      );
    },
  );
  return ok ?? false;
}

/// 消すなどの取り消せない操作の確認。消してよければ true。
/// [message] は「◯◯を削除しますか？相手の一覧からも消えます。」の形。最初の「？」までを見出し、残りを説明にする。
Future<bool> confirmDelete(BuildContext context, String message) {
  final l = context.l10n;
  final (title, body) = splitQuestion(message);
  return showConfirmDialog(
    context,
    title: title,
    body: body,
    cancelLabel: l.commonCancel,
    confirmLabel: l.commonConfirmDelete,
    destructive: true,
  );
}

/// 「◯◯しますか？説明。」を、問い (見出し) と説明に分ける。問いがなければ、全部を説明にする。
(String?, String?) splitQuestion(String message) {
  final m = RegExp(r'^(.+?[？?])\s*(.*)$', dotAll: true).firstMatch(message);
  if (m == null) return (null, message);
  final rest = m.group(2)!.trim();
  return (m.group(1)!.trim(), rest.isEmpty ? null : rest);
}

/// 書きかけのまま閉じてよいかの確認。閉じてよければ true。
Future<bool> confirmDiscard(BuildContext context) {
  final l = context.l10n;
  return showConfirmDialog(
    context,
    title: l.discardTitle,
    body: l.discardBody,
    cancelLabel: l.discardKeepEditing,
    confirmLabel: l.discardConfirm,
    destructive: true,
    cancelKey: const Key('discard.keep'),
    confirmKey: const Key('discard.confirm'),
  );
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
