import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'l10n.dart';

/// 確認のダイアログ (docs/DESIGN.md「ダイアログ」)。見出し → 説明 → ボタンの形にそろえる。
/// ボタンは、やめる方を灰色の文字、進める方をミントの塗りにする。取り消せない操作 ([destructive]) は赤の線と文字にする
/// (塗らない。赤い塊がほかの塗りのボタンより強く見えすぎるので。docs/DESIGN.md の「色」)。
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
        title: title == null ? null : Text(keepLastPhrase(title)),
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
          if (destructive)
            OutlinedButton(
              key: confirmKey,
              style: OutlinedButton.styleFrom(
                foregroundColor: scheme.error,
                side: BorderSide(color: scheme.error, width: 1.5),
              ),
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(confirmLabel),
            )
          else
            FilledButton(
              key: confirmKey,
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(confirmLabel),
            ),
        ],
      );
    },
  );
  return ok ?? false;
}

/// 見出しの終わりの言葉 (「削除しますか？」など) を、行の途中で折らないようにする。
/// 日本語は文字ごとに折れるので、「「鎌倉の大仏」の予定を削除し / ますか？」のように語の途中で折れていた。
/// 最後の「」」「を」「から」([marks]) より後ろの文字を、見えない語結合子 (U+2060) でつなぐ。読み上げと文字は変わらない。
String keepLastPhrase(
  String text, {
  List<String> marks = const ['」', 'を', 'から'],
}) {
  var start = 0;
  for (final mark in marks) {
    final i = text.lastIndexOf(mark);
    if (i >= 0) start = math.max(start, i + mark.length);
  }
  // 区切りがなければ (短い見出しなど)、そのまま
  if (start == 0) return text;
  final tail = text.substring(start);
  // 長すぎる終わりはつながない (1 行に入らなくなるので)
  if (tail.length < 2 || tail.length > 10) return text;
  return text.substring(0, start) +
      tail.runes.map(String.fromCharCode).join('\u2060');
}

/// 消すなどの取り消せない操作の確認。消してよければ true。
/// [title] は問い (「◯◯を削除しますか？」)、[body] は説明 (「相手の一覧からも消えます。」)。
/// 題や名前に「？」が入っていても見出しが割れないよう、文は分けて渡す。
Future<bool> confirmDelete(
  BuildContext context, {
  String? title,
  String? body,
}) {
  final l = context.l10n;
  return showConfirmDialog(
    context,
    title: title,
    body: body,
    cancelLabel: l.commonCancel,
    confirmLabel: l.commonConfirmDelete,
    destructive: true,
  );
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
