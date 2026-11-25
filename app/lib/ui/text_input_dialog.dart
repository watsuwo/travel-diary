import 'package:material_ui/material_ui.dart';

/// 1 行の文字を入力してもらうダイアログ。入力した文字 (前後の空白を除く)、やめたら null。
/// 入力欄はダイアログが持つので、閉じるアニメーションの途中で破棄されることがない。
Future<String?> showTextInputDialog(
  BuildContext context, {
  required String title,
  String label = '',
  String initial = '',
  String submitLabel = '保存',
  Key? fieldKey,
  Key? submitKey,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _TextInputDialog(
      title: title,
      label: label,
      initial: initial,
      submitLabel: submitLabel,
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
      content: TextField(
        key: widget.fieldKey,
        controller: _controller,
        autofocus: true,
        decoration: InputDecoration(labelText: widget.label),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('やめる'),
        ),
        TextButton(
          key: widget.submitKey,
          onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
          child: Text(widget.submitLabel),
        ),
      ],
    );
  }
}
