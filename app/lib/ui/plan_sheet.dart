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
import 'pick_field.dart';
import 'save_action.dart';
import 'place_field.dart';
import 'plan_import_screen.dart';
import 'time_pick_sheet.dart';

/// 予定の追加・編集のシート (07 カレンダー)。名前・日付・行きたい場所とメモ (なくてもよい) を入れる。
/// [editing] がなければ [date] の日で新しく足す。行きたい場所を選んで名前が空なら、場所の名前を入れる。
/// いちばん上で、ふたりの予定か自分の個人の予定かを選ぶ (個人の予定は行きたい場所を付けない。07 個人の予定)。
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
  late final _initialEnd = dateOnly(widget.editing?.lastDay ?? _initialDate);
  late final _title = TextEditingController(text: widget.editing?.title);
  late final _memo = TextEditingController(text: widget.editing?.memo);
  late DateTime _date = _initialDate;

  /// 最後の日 (1 日の予定は [_date] と同じ)。
  late DateTime _end = _initialEnd;
  late String? _startTime = widget.editing?.startTime;
  late List<String> _placeIds = [...?widget.editing?.placeIds];
  late final _initialPersonal = widget.editing?.personal ?? false;
  late bool _personal = _initialPersonal;
  var _saving = false;

  bool get _dirty =>
      !_saving &&
      (_title.text.trim() != (widget.editing?.title ?? '').trim() ||
          _date != _initialDate ||
          _end != _initialEnd ||
          _startTime != widget.editing?.startTime ||
          _personal != _initialPersonal ||
          _memo.text.trim() != (widget.editing?.memo ?? '') ||
          !listEquals(_placeIds, widget.editing?.placeIds ?? const []));

  @override
  void dispose() {
    _title.dispose();
    _memo.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final today = ref.read(clockProvider)();
    final picked = await pickPlanDates(
      context,
      today: today,
      initial: _date,
      initialEnd: _end,
      first: _date.isBefore(DateTime(today.year - 1))
          ? _date
          : DateTime(today.year - 1),
      last: _end.isAfter(DateTime(today.year + 3))
          ? _end
          : DateTime(today.year + 3),
    );
    if (picked case (final start, final end)? when mounted) {
      setState(() {
        _date = dateOnly(start);
        _end = dateOnly(end);
      });
    }
  }

  Future<void> _pickTime() async {
    final picked = await pickStartTime(context, _startTime);
    if (picked != null) setState(() => _startTime = picked);
  }

  /// 07 予定の取り込みを開く。取り込んだら、このシートも閉じて件数を知らせる (書きかけの名前は使わない)。
  Future<void> _openImport() async {
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final added = await Navigator.of(context)
        .push<int>(MaterialPageRoute(builder: (_) => const PlanImportScreen()));
    if (added == null || !mounted) return;
    Navigator.of(context).pop();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l.planImportDone(added))));
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final controller = ref.read(appControllerProvider.notifier);
    final data = ref.read(appControllerProvider).value;
    final places = _personal
        ? const <Place>[]
        : [for (final id in _placeIds) ?data?.placeById(id)];
    final title = _title.text.trim();
    final memo = _memo.text.trim();
    final saved = await trySave(context, () async {
      if (widget.editing case final plan?) {
        await controller.updatePlan(
          plan,
          title: title,
          date: _date,
          endDate: _end,
          places: places,
          startTime: _startTime,
          personal: _personal,
          memo: memo,
        );
      } else {
        await controller.addPlan(
          title: title,
          date: _date,
          endDate: _end,
          places: places,
          startTime: _startTime,
          personal: _personal,
          memo: memo,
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
            // キーボードを出すと入りきらないことがあるので、見出しの下は送れるようにする
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.only(right: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 8),
                    // ふたりの予定か、自分の個人の予定か (個人の予定も相手に見える。直せるのは自分だけ)
                    SegmentedButton<bool>(
                      key: const Key('plan.owner'),
                      showSelectedIcon: false,
                      segments: [
                        ButtonSegment(
                          value: false,
                          icon: const Icon(Icons.people_outline),
                          label: Text(
                            l.planOwnerPair,
                            key: const Key('plan.owner.pair'),
                          ),
                        ),
                        ButtonSegment(
                          value: true,
                          icon: const Icon(Icons.person_outline),
                          label: Text(
                            l.planOwnerMe,
                            key: const Key('plan.owner.me'),
                          ),
                        ),
                      ],
                      selected: {_personal},
                      onSelectionChanged: (v) =>
                          setState(() => _personal = v.first),
                    ),
                    if (_personal) ...[
                      const SizedBox(height: 6),
                      Text(
                        l.planPersonalHint,
                        key: const Key('plan.personalHint'),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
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
                    // 日付は、入力欄と同じ形の欄を押して選ぶ。何日も続く予定は「12月27日(日)〜12月29日(火)」
                    // (日数まで入れると欄の中で折り返すので、日数は日付のシートで出す)
                    PickField(
                      key: const Key('plan.date'),
                      labelText: l.planDateLabel,
                      icon: Icons.calendar_month_outlined,
                      value: _end == _date
                          ? formatDate(l, _date)
                          : l.planDateRange(
                              formatDate(l, _date),
                              formatDate(l, _end),
                            ),
                      placeholder: '',
                      onTap: _pickDate,
                    ),
                    const SizedBox(height: 12),
                    // 開始時刻はなくてもよい。入れたら、右の × で外せる
                    PickField(
                      key: const Key('plan.time'),
                      label: optionalLabel(context, l.planTimeLabel),
                      icon: Icons.schedule,
                      value: _startTime,
                      placeholder: l.planTimeUnset,
                      onTap: _pickTime,
                      trailing: _startTime == null
                          ? null
                          : IconButton(
                              key: const Key('plan.time.clear'),
                              tooltip: l.planTimeClear,
                              icon: const Icon(Icons.close),
                              onPressed: () =>
                                  setState(() => _startTime = null),
                            ),
                    ),
                    // 個人の予定は、行きたい場所を付けない (おでかけではないので「行った」に数えない)
                    if (!_personal) ...[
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
                    ],
                    const SizedBox(height: 12),
                    // メモはなくてもよい。持ち物や待ち合わせなど、ふたりで見る書き置き
                    TextField(
                      key: const Key('plan.memo'),
                      controller: _memo,
                      minLines: 2,
                      maxLines: 6,
                      maxLength: maxPlanMemoLength,
                      keyboardType: TextInputType.multiline,
                      textInputAction: TextInputAction.newline,
                      textCapitalization: TextCapitalization.sentences,
                      // 文字数は上限に近づいたときだけ出す
                      buildCounter:
                          (
                            context, {
                            required currentLength,
                            required isFocused,
                            required maxLength,
                          }) => currentLength > maxPlanMemoLength - 100
                          ? Text('$currentLength / $maxLength')
                          : null,
                      decoration: InputDecoration(
                        label: optionalLabel(context, l.planMemoLabel),
                        hintText: l.planMemoHint,
                        prefixIcon: const Icon(Icons.edit_note),
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 20),
                    FormSaveButton(
                      key: const Key('plan.save'),
                      label: editing ? l.commonSave : l.calendarAddPlanSubmit,
                      onPressed: _title.text.trim().isEmpty || _saving
                          ? null
                          : _save,
                    ),
                    // 追加のときだけ、ほかのカレンダーから取り込む入口 (07 予定の取り込み)
                    if (!editing) ...[
                      const SizedBox(height: 4),
                      TextButton.icon(
                        key: const Key('plan.import'),
                        icon: const Icon(Icons.download_outlined),
                        label: Text(l.planImportOpen),
                        onPressed: _saving ? null : _openImport,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
