import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../state/app_controller.dart';
import 'confirm.dart';
import 'diary_calendar.dart';
import 'format.dart';
import 'field_label.dart';
import 'l10n.dart';
import 'save_action.dart';
import 'place_field.dart';
import 'time_pick_sheet.dart';

/// 予定の追加・編集のシート (07 カレンダー)。名前・日付・行きたい場所 (なくてもよい) を入れる。
/// [editing] がなければ [date] の日で新しく足す。行きたい場所を選んで名前が空なら、場所の名前を入れる。
Future<void> showPlanSheet(
  BuildContext context, {
  Plan? editing,
  DateTime? date,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  // 引いて閉じると書きかけの確認を通らないので、閉じるのは右上のボタンと外側から
  enableDrag: false,
  builder: (_) => PlanSheet(editing: editing, date: date),
);

class PlanSheet extends ConsumerStatefulWidget {
  const PlanSheet({super.key, this.editing, this.date});

  final Plan? editing;
  final DateTime? date;

  @override
  ConsumerState<PlanSheet> createState() => _PlanSheetState();
}

class _PlanSheetState extends ConsumerState<PlanSheet> {
  late final _initialDate = dateOnly(
    widget.editing?.date ?? widget.date ?? ref.read(clockProvider)(),
  );
  late final _title = TextEditingController(text: widget.editing?.title);
  late DateTime _date = _initialDate;
  late String? _startTime = widget.editing?.startTime;
  late List<String> _placeIds = [...?widget.editing?.placeIds];
  var _saving = false;

  bool get _dirty =>
      !_saving &&
      (_title.text.trim() != (widget.editing?.title ?? '').trim() ||
          _date != _initialDate ||
          _startTime != widget.editing?.startTime ||
          !listEquals(_placeIds, widget.editing?.placeIds ?? const []));

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final today = ref.read(clockProvider)();
    final picked = await pickDiaryDate(
      context,
      today: today,
      initial: _date,
      first: _date.isBefore(DateTime(today.year - 1))
          ? _date
          : DateTime(today.year - 1),
      last: _date.isAfter(DateTime(today.year + 3))
          ? _date
          : DateTime(today.year + 3),
    );
    if (picked != null && mounted) setState(() => _date = dateOnly(picked));
  }

  Future<void> _pickTime() async {
    final picked = await pickStartTime(context, _startTime);
    if (picked != null) setState(() => _startTime = picked);
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final controller = ref.read(appControllerProvider.notifier);
    final data = ref.read(appControllerProvider).value;
    final places = [for (final id in _placeIds) ?data?.placeById(id)];
    final title = _title.text.trim();
    final saved = await trySave(context, () async {
      if (widget.editing case final plan?) {
        await controller.updatePlan(
          plan,
          title: title,
          date: _date,
          places: places,
          startTime: _startTime,
        );
      } else {
        await controller.addPlan(
          title: title,
          date: _date,
          places: places,
          startTime: _startTime,
        );
      }
    });
    if (!mounted) return;
    if (saved) {
      Navigator.of(context).pop();
    } else {
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final editing = widget.editing != null;
    return DiscardGuard(
      dirty: _dirty,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          8,
          8,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    editing ? l.planEditTitle : l.planAddTitle,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  key: const Key('plan.close'),
                  tooltip: l.commonCloseTooltip,
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 8),
                  TextField(
                    key: const Key('plan.title'),
                    controller: _title,
                    autofocus: !editing,
                    textInputAction: TextInputAction.done,
                    decoration: InputDecoration(
                      labelText: l.calendarAddPlanLabel,
                      prefixIcon: const Icon(Icons.event_outlined),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 12),
                  // 日付は、入力欄と同じ形の欄を押して選ぶ
                  InkWell(
                    key: const Key('plan.date'),
                    borderRadius: BorderRadius.circular(14),
                    onTap: _pickDate,
                    child: InputDecorator(
                      decoration: InputDecoration(
                        labelText: l.planDateLabel,
                        prefixIcon: const Icon(Icons.calendar_month_outlined),
                        suffixIcon: const Icon(Icons.expand_more),
                      ),
                      child: Text(
                        formatDate(l, _date),
                        style: theme.textTheme.bodyLarge,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // 開始時刻はなくてもよい。入れたら、右の × で外せる
                  InkWell(
                    key: const Key('plan.time'),
                    borderRadius: BorderRadius.circular(14),
                    onTap: _pickTime,
                    child: InputDecorator(
                      decoration: InputDecoration(
                        label: optionalLabel(context, l.planTimeLabel),
                        prefixIcon: const Icon(Icons.schedule),
                        suffixIcon: _startTime == null
                            ? const Icon(Icons.expand_more)
                            : IconButton(
                                key: const Key('plan.time.clear'),
                                tooltip: l.planTimeClear,
                                icon: const Icon(Icons.close),
                                onPressed: () =>
                                    setState(() => _startTime = null),
                              ),
                      ),
                      child: Text(
                        _startTime ?? l.planTimeUnset,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: _startTime == null
                              ? theme.colorScheme.onSurfaceVariant
                              : null,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  PlacesField(
                    keyPrefix: 'plan',
                    label: l.planPlaceLabel,
                    value: _placeIds,
                    onChanged: (ids) => setState(() {
                      _placeIds = ids;
                      // 名前がまだなければ、最初の場所の名前を入れる
                      final first = ref
                          .read(appControllerProvider)
                          .value
                          ?.placeById(ids.firstOrNull);
                      if (first != null && _title.text.trim().isEmpty) {
                        _title.text = first.name;
                      }
                    }),
                  ),
                  const SizedBox(height: 20),
                  FilledButton(
                    key: const Key('plan.save'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                    ),
                    onPressed: _title.text.trim().isEmpty || _saving
                        ? null
                        : _save,
                    child: Text(
                      editing ? l.commonSave : l.calendarAddPlanSubmit,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
