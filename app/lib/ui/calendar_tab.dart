import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/anniversary.dart';
import '../domain/models.dart';
import '../domain/special_days.dart';
import '../state/app_controller.dart';
import 'confirm.dart';
import 'format.dart';
import 'l10n.dart';
import 'make_memory_screen.dart';
import 'text_input_dialog.dart';

/// 07 カレンダー。ふたりの予定と記念日を月の表に出し、選んだ日の予定を下に並べる。
/// 個人の予定 (端末カレンダーの「予定あり」) は灰色の点で出す (設定で読み取りをオンにした人の分)。
class CalendarTab extends ConsumerStatefulWidget {
  const CalendarTab({super.key});

  @override
  ConsumerState<CalendarTab> createState() => CalendarTabState();
}

class CalendarTabState extends ConsumerState<CalendarTab> {
  late DateTime _month;
  late DateTime _selected;

  @override
  void initState() {
    super.initState();
    final today = dateOnly(ref.read(clockProvider)());
    _month = DateTime(today.year, today.month);
    _selected = today;
  }

  /// 選んでいる日に予定を足す (下部タブの画面の追加ボタンから呼ぶ)。
  Future<void> addPlan() async {
    final l = context.l10n;
    final text = await showTextInputDialog(
      context,
      title: l.calendarAddPlanTitle(formatDate(l, _selected)),
      label: l.calendarAddPlanLabel,
      submitLabel: l.calendarAddPlanSubmit,
      fieldKey: const Key('calendar.title'),
      submitKey: const Key('calendar.save'),
    );
    if (text == null || text.isEmpty) return;
    await ref
        .read(appControllerProvider.notifier)
        .addPlan(title: text, date: _selected);
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appControllerProvider).requireValue;
    final today = dateOnly(ref.watch(clockProvider)());
    final pair = data.pair!;
    final l = context.l10n;
    final plansByDay = <DateTime, List<Plan>>{};
    for (final p in data.plans) {
      (plansByDay[p.date] ??= []).add(p);
    }
    final anniversaryDays = _anniversariesIn(l, pair.startedOn, _month);
    // 付き合った日のほかの記念日 (誕生日など) も同じ点で出す
    for (final MapEntry(:key, :value) in specialDaysInMonth(
      data.specialDays,
      _month,
    ).entries) {
      final labels = [for (final d in value) specialDayLabel(l, d, key)];
      anniversaryDays[key] = [
        ?anniversaryDays[key],
        ...labels,
      ].join(l.listSeparator);
    }
    final dayPlans = plansByDay[_selected] ?? const [];
    final doneMemoryPlans = {for (final m in data.memories) m.planId};

    return Scaffold(
      appBar: AppBar(title: Text(l.calendarTitle)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 88),
        children: [
          Row(
            children: [
              IconButton(
                tooltip: l.calendarPrevMonth,
                icon: const Icon(Icons.chevron_left),
                onPressed: () => setState(
                  () => _month = DateTime(_month.year, _month.month - 1),
                ),
              ),
              Expanded(
                child: Text(
                  formatMonth(l, _month),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              IconButton(
                tooltip: l.calendarNextMonth,
                icon: const Icon(Icons.chevron_right),
                onPressed: () => setState(
                  () => _month = DateTime(_month.year, _month.month + 1),
                ),
              ),
            ],
          ),
          _MonthGrid(
            month: _month,
            today: today,
            selected: _selected,
            planDays: plansByDay.keys.toSet(),
            anniversaryDays: anniversaryDays.keys.toSet(),
            busyDays: data.busyDays,
            onSelect: (d) => setState(() => _selected = d),
          ),
          const Divider(),
          ListTile(
            title: Text(formatDate(l, _selected)),
            subtitle: anniversaryDays[_selected] == null
                ? null
                : Text(anniversaryDays[_selected]!),
          ),
          if (dayPlans.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(l.calendarNoPlans),
            ),
          for (final p in dayPlans)
            ListTile(
              leading: const Icon(Icons.event),
              title: Text(p.title),
              subtitle: p.address.isEmpty && p.memo.isEmpty
                  ? null
                  : Text(
                      [
                        p.address,
                        p.memo,
                      ].where((s) => s.isNotEmpty).join(l.listSeparator),
                    ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (p.date.isBefore(today.add(const Duration(days: 1))) &&
                      !doneMemoryPlans.contains(p.id))
                    IconButton(
                      tooltip: l.calendarMakeMemoryTooltip,
                      icon: const Icon(Icons.photo_camera_outlined),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => MakeMemoryScreen(fromPlan: p),
                        ),
                      ),
                    ),
                  IconButton(
                    tooltip: l.commonDeleteTooltip,
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () async {
                      if (await confirmDelete(
                        context,
                        l.calendarDeletePlanConfirm(p.title),
                      )) {
                        await ref
                            .read(appControllerProvider.notifier)
                            .deletePlan(p.id);
                      }
                    },
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// その月にある記念日 (日付 → 表示名)。
  Map<DateTime, String> _anniversariesIn(
    AppLocalizations l,
    DateTime startedOn,
    DateTime month,
  ) {
    final result = <DateTime, String>{};
    final first = DateTime(month.year, month.month);
    final last = DateTime(month.year, month.month + 1, 0);
    var d = first;
    while (!d.isAfter(last)) {
      final a = nextAnniversary(startedOn, d);
      if (a.date.isAfter(last)) break;
      result[a.date] = anniversaryLabel(l, a);
      d = a.date.add(const Duration(days: 1));
      d = DateTime(d.year, d.month, d.day);
    }
    return result;
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.month,
    required this.today,
    required this.selected,
    required this.planDays,
    required this.anniversaryDays,
    this.busyDays = const {},
    required this.onSelect,
  });

  final DateTime month;
  final DateTime today;
  final DateTime selected;
  final Set<DateTime> planDays;

  /// ふたりのどちらかに「予定あり」の日 (端末カレンダー。中身は出さない)。
  final Set<DateTime> busyDays;
  final Set<DateTime> anniversaryDays;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // 日曜はじまり
    final first = DateTime(month.year, month.month);
    final leading = first.weekday % 7;
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final cells = leading + daysInMonth;
    // 日曜から土曜の 1 文字 (日 月 火… / S M T…)
    final weekdays = MaterialLocalizations.of(context).narrowWeekdays;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Column(
        children: [
          Row(
            children: [
              for (final w in weekdays)
                Expanded(
                  child: Center(
                    child: Text(
                      w,
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ),
                ),
            ],
          ),
          GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              for (var i = 0; i < cells; i++)
                if (i < leading)
                  const SizedBox()
                else
                  _cell(
                    context,
                    scheme,
                    DateTime(month.year, month.month, i - leading + 1),
                  ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _cell(BuildContext context, ColorScheme scheme, DateTime d) {
    final isSelected = d == selected;
    final isToday = d == today;
    return InkWell(
      key: Key('calendar.day.${d.month}-${d.day}'),
      customBorder: const CircleBorder(),
      onTap: () => onSelect(d),
      child: Container(
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isSelected ? scheme.primary : null,
          border: isToday && !isSelected
              ? Border.all(color: scheme.primary)
              : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '${d.day}',
              style: TextStyle(color: isSelected ? scheme.onPrimary : null),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (planDays.contains(d))
                  _dot(isSelected ? scheme.onPrimary : scheme.primary),
                if (anniversaryDays.contains(d)) _dot(scheme.tertiary),
                if (busyDays.contains(d))
                  _dot(
                    isSelected ? scheme.onPrimary : scheme.outline,
                    key: Key('calendar.busy.${ymd(d)}'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _dot(Color color, {Key? key}) => Container(
    key: key,
    width: 5,
    height: 5,
    margin: const EdgeInsets.symmetric(horizontal: 1),
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}
