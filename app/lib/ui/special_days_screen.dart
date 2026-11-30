import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../domain/special_days.dart';
import '../state/app_controller.dart';
import 'confirm.dart';
import 'format.dart';
import 'l10n.dart';

/// 設定の「記念日」。付き合った日のほかの記念日 (誕生日・初めて会った日・結婚記念日など) を足す・直す・消す。
/// カレンダーに出し、ホームでも近づくと出す。保存するのは日付だけ。
class SpecialDaysScreen extends ConsumerWidget {
  const SpecialDaysScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appControllerProvider).requireValue;
    final today = dateOnly(ref.watch(clockProvider)());
    final l = context.l10n;
    // 近い順 (くり返さずに過ぎたものは最後)
    final days = [...data.specialDays]
      ..sort((a, b) {
        final x = nextOccurrence(a, today);
        final y = nextOccurrence(b, today);
        if (x == null || y == null) return x == null ? (y == null ? 0 : 1) : -1;
        return x.compareTo(y);
      });
    return Scaffold(
      appBar: AppBar(title: Text(l.specialDaysTitle)),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('specialDays.add'),
        icon: const Icon(Icons.add),
        label: Text(l.specialDaysAdd),
        onPressed: () => showSpecialDaySheet(context),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 88),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
            child: Text(
              l.specialDaysShared,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          if (days.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(l.specialDaysEmpty),
            ),
          for (final d in days)
            Card(
              child: ListTile(
                key: Key('specialDays.item.${d.id}'),
                leading: CircleAvatar(
                  backgroundColor: Theme.of(context)
                      .colorScheme
                      .secondaryContainer,
                  child: Icon(
                    // ハートでは飾らない (DESIGN.md の方針)
                    d.kind == SpecialDayKind.birthday
                        ? Icons.cake_outlined
                        : Icons.flag_outlined,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                title: Text(specialDayLabel(l, d)),
                subtitle: Text(formatDateWithYear(l, d.date)),
                onTap: () => showSpecialDaySheet(context, editing: d),
                trailing: IconButton(
                  tooltip: l.commonDeleteTooltip,
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    if (await confirmDelete(
                      context,
                      l.specialDayDeleteConfirm(d.title),
                    )) {
                      await ref
                          .read(appControllerProvider.notifier)
                          .deleteSpecialDay(d.id);
                    }
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 記念日を足す・直すシート。[kind] を渡すと、その種類で開く (ホームの誕生日の案内から)。
Future<void> showSpecialDaySheet(
  BuildContext context, {
  SpecialDay? editing,
  SpecialDayKind? kind,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => SpecialDaySheet(editing: editing, kind: kind),
  );
}

class SpecialDaySheet extends ConsumerStatefulWidget {
  const SpecialDaySheet({super.key, this.editing, this.kind});

  final SpecialDay? editing;
  final SpecialDayKind? kind;

  @override
  ConsumerState<SpecialDaySheet> createState() => _SpecialDaySheetState();
}

class _SpecialDaySheetState extends ConsumerState<SpecialDaySheet> {
  late var _kind =
      widget.editing?.kind ?? widget.kind ?? SpecialDayKind.birthday;
  late final _title = TextEditingController(text: widget.editing?.title);
  late DateTime? _date = widget.editing?.date;
  late var _yearly = widget.editing?.yearly ?? true;

  @override
  void initState() {
    super.initState();
    // 誕生日は、はじめは自分の名前を入れる (相手の分は名前を直して足す)
    if (widget.editing == null && _kind == SpecialDayKind.birthday) {
      final data = ref.read(appControllerProvider).requireValue;
      _title.text = data.pair?.names[data.uid] ?? '';
    }
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  bool get _ready => _title.text.trim().isNotEmpty && _date != null;

  void _setKind(SpecialDayKind kind) {
    if (kind == _kind) return;
    final data = ref.read(appControllerProvider).requireValue;
    final myName = data.pair?.names[data.uid] ?? '';
    setState(() {
      // 種類を変えたとき、はじめに入れた自分の名前だけを消す (入力した文字は残す)
      if (kind == SpecialDayKind.other && _title.text == myName) _title.clear();
      if (kind == SpecialDayKind.birthday && _title.text.isEmpty) {
        _title.text = myName;
      }
      _kind = kind;
    });
  }

  Future<void> _pickDate() async {
    final today = dateOnly(ref.read(clockProvider)());
    final picked = await showDatePicker(
      context: context,
      initialDate:
          _date ??
          (_kind == SpecialDayKind.birthday
              ? DateTime(today.year - 25, today.month, today.day)
              : today),
      firstDate: DateTime(1900),
      lastDate: DateTime(today.year + 30, 12, 31),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _save() async {
    final controller = ref.read(appControllerProvider.notifier);
    final editing = widget.editing;
    final title = _title.text.trim();
    final date = dateOnly(_date!);
    final yearly = _kind == SpecialDayKind.birthday || _yearly;
    if (editing == null) {
      await controller.addSpecialDay(
        kind: _kind,
        title: title,
        date: date,
        yearly: yearly,
      );
    } else {
      await controller.updateSpecialDay(
        editing.copyWith(kind: _kind, title: title, date: date, yearly: yearly),
      );
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final birthday = _kind == SpecialDayKind.birthday;
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.editing == null
                  ? l.specialDaysAdd
                  : l.specialDaysEditTitle,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  key: const Key('specialDay.kind.birthday'),
                  label: Text(l.specialDayKindBirthday),
                  selected: birthday,
                  onSelected: (_) => _setKind(SpecialDayKind.birthday),
                ),
                ChoiceChip(
                  key: const Key('specialDay.kind.other'),
                  label: Text(l.specialDayKindOther),
                  selected: !birthday,
                  onSelected: (_) => _setKind(SpecialDayKind.other),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('specialDay.title'),
              controller: _title,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: birthday
                    ? l.specialDayNameBirthday
                    : l.specialDayNameOther,
              ),
            ),
            if (!birthday) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final preset in [
                    l.specialDayPresetMet,
                    l.specialDayPresetWedding,
                  ])
                    ActionChip(
                      label: Text(preset),
                      onPressed: () => setState(() => _title.text = preset),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const Key('specialDay.date'),
              icon: const Icon(Icons.event),
              label: Text(
                _date == null
                    ? l.specialDayPickDate
                    : l.specialDayDate(formatDateWithYear(l, _date!)),
              ),
              onPressed: _pickDate,
            ),
            if (!birthday)
              SwitchListTile(
                key: const Key('specialDay.yearly'),
                contentPadding: EdgeInsets.zero,
                title: Text(l.specialDayYearly),
                value: _yearly,
                onChanged: (v) => setState(() => _yearly = v),
              ),
            const SizedBox(height: 8),
            FilledButton(
              key: const Key('specialDay.save'),
              onPressed: _ready ? _save : null,
              child: Text(l.commonSave),
            ),
          ],
        ),
      ),
    );
  }
}
