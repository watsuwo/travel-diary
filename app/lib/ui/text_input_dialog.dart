import 'package:material_ui/material_ui.dart';

import 'l10n.dart';

/// 1 行の文字を入力してもらうダイアログ。入力した文字 (前後の空白を除く)、やめたら null。
/// submitLabel を渡さなければ「保存」。
/// 入力欄はダイアログが持つので、閉じるアニメーションの途中で破棄されることがない。
Future<String?> showTextInputDialog(
  BuildContext context, {
  required String title,
  String label = '',
  String initial = '',
  String? submitLabel,
  Key? fieldKey,
  Key? submitKey,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _TextInputDialog(
      title: title,
      label: label,
      initial: initial,
      submitLabel: submitLabel ?? context.l10n.commonSave,
      fieldKey: fieldKey,
      submitKey: submitKey,
    ),
  );
}

class _TextInputDialog extends StatefulWidget {
  const _TextInputDialog({
    required this.title,
    required this.label,
    required this.initial,
    required this.submitLabel,
    this.fieldKey,
    this.submitKey,
  });

  final String title;
  final String label;
  final String initial;
  final String submitLabel;
  final Key? fieldKey;
  final Key? submitKey;

  @override
  State<_TextInputDialog> createState() => _TextInputDialogState();
}

class _TextInputDialogState extends State<_TextInputDialog> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      // 文字を大きくしてキーボードが出ても、はみ出さずに保存まで届くように
      scrollable: true,
      content: TextField(
        key: widget.fieldKey,
        controller: _controller,
        autofocus: true,
        decoration: InputDecoration(labelText: widget.label),
      ),
      actions: [
        TextButton(
          style: TextButton.styleFrom(
            foregroundColor: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.l10n.commonCancel),
        ),
        FilledButton(
          key: widget.submitKey,
          onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
          child: Text(widget.submitLabel),
        ),
      ],
    );
  }
}
