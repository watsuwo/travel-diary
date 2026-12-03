import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../state/app_controller.dart';
import 'confirm.dart';
import 'format.dart';
import 'date_wheel_sheet.dart';
import 'l10n.dart';

/// 好きな名前の記念日を足す・直す (設定の「ふたり」から)。毎年くり返す。
/// [editing] を渡すと、その記念日を直す (削除もできる)。
Future<void> showAnniversaryDialog(
  BuildContext context, {
  SpecialDay? editing,
}) => showDialog<void>(
  context: context,
  builder: (_) => _AnniversaryDialog(editing: editing),
);

class _AnniversaryDialog extends ConsumerStatefulWidget {
  const _AnniversaryDialog({this.editing});

  final SpecialDay? editing;

  @override
  ConsumerState<_AnniversaryDialog> createState() => _AnniversaryDialogState();
}

class _AnniversaryDialogState extends ConsumerState<_AnniversaryDialog> {
  late final _title = TextEditingController(text: widget.editing?.title ?? '');
  late DateTime? _date = widget.editing?.date;

  @override
  void initState() {
    super.initState();
    _title.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final today = dateOnly(ref.read(clockProvider)());
    final picked = await pickDateWheel(
      context,
      // 名前を入れていれば、その名前を見出しにする (「初めて会った日」)
      title: _title.text.trim().isEmpty
          ? context.l10n.anniversaryDate
          : _title.text.trim(),
      initial: _date ?? today,
      first: DateTime(1900),
      last: DateTime(today.year + 10, 12, 31),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    final date = _date;
    if (title.isEmpty || date == null) return;
    final controller = ref.read(appControllerProvider.notifier);
    final editing = widget.editing;
    final navigator = Navigator.of(context);
    if (editing == null) {
      await controller.addAnniversary(title: title, date: date);
    } else {
      await controller.updateAnniversary(editing, title: title, date: date);
    }
    navigator.pop();
  }

  Future<void> _delete(SpecialDay day) async {
    final navigator = Navigator.of(context);
    final controller = ref.read(appControllerProvider.notifier);
    final l = context.l10n;
    if (await confirmDelete(
      context,
      title: l.anniversaryDeleteTitle(day.title),
      body: l.anniversaryDeleteConfirm,
    )) {
      await controller.deleteSpecialDay(day.id);
      navigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final editing = widget.editing;
    final date = _date;
    final canSave = _title.text.trim().isNotEmpty && date != null;
    return AlertDialog(
      title: Text(
        editing == null ? l.anniversaryAddTitle : l.anniversaryEditTitle,
      ),
      // 文字を大きくしてキーボードが出ると、画面に収まらないことがあるのでスクロールできるようにする
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const Key('anniversary.title'),
            controller: _title,
            autofocus: editing == null,
            maxLength: 100,
            // 文字数は、上限に近づいたときだけ出す
            buildCounter: (
              _, {
              required currentLength,
              required isFocused,
              maxLength,
            }) => currentLength > 80 ? Text('$currentLength/$maxLength') : null,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              labelText: l.anniversaryName,
              hintText: l.anniversaryNameHint,
            ),
          ),
          const SizedBox(height: 4),
          ListTile(
            key: const Key('anniversary.date'),
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.event_outlined),
            title: Text(l.anniversaryDate),
            subtitle: Text(
              date == null ? l.anniversaryDateUnset : formatBirthday(l, date),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: _pickDate,
          ),
          Text(l.anniversaryNote, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
      actions: [
        if (editing != null)
          TextButton(
            key: const Key('anniversary.delete'),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => _delete(editing),
            child: Text(l.commonConfirmDelete),
          ),
        TextButton(
          style: TextButton.styleFrom(
            foregroundColor: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l.commonCancel),
        ),
        FilledButton(
          key: const Key('anniversary.save'),
          onPressed: canSave ? _save : null,
          child: Text(l.commonSave),
        ),
      ],
    );
  }
}
