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
import 'plan_detail_screen.dart';
import 'section_heading.dart';
import 'text_input_dialog.dart';

/// 07 カレンダー。ふたりの予定と記念日を月の表に出し、選んだ日の予定を下に並べる。
/// 個人の予定 (端末カレンダーの「予定あり」) は灰色の輪で出す (設定で読み取りをオンにした人の分)。
/// 点は色だけで見分けなくてよいよう、形を変え、月の表の下に凡例を置く (docs/DESIGN.md「07 カレンダーの点」)。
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

  /// その日の月を開いて、その日を選ぶ (ホームの次のおでかけから)。
  void show(DateTime day) => setState(() {
    _selected = dateOnly(day);
    _month = DateTime(day.year, day.month);
  });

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
    final theme = Theme.of(context);
    final doneMemoryPlans = {for (final m in data.memories) m.planId};

    return Scaffold(
      appBar: AppBar(title: Text(l.calendarTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 88),
        children: [
          // 月の表は白いカードにのせる
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
              child: Column(
                children: [
                  Row(
                    children: [
                      IconButton(
                        tooltip: l.calendarPrevMonth,
                        icon: const Icon(Icons.chevron_left),
                        onPressed: () => setState(
                          () =>
                              _month = DateTime(_month.year, _month.month - 1),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          formatMonth(l, _month),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                      IconButton(
                        tooltip: l.calendarNextMonth,
                        icon: const Icon(Icons.chevron_right),
                        onPressed: () => setState(
                          () =>
                              _month = DateTime(_month.year, _month.month + 1),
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
                  _Legend(showBusy: data.busy.isNotEmpty),
                ],
              ),
            ),
          ),
          SectionHeading(formatDate(l, _selected)),
          if (anniversaryDays[_selected] case final a?)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
              child: Row(
                children: [
                  Icon(
                    Icons.flag_outlined,
                    size: 18,
                    color: theme.colorScheme.tertiary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(child: Text(a)),
                ],
              ),
            ),
          if (dayPlans.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                l.calendarNoPlans,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          for (final p in dayPlans)
            Card(
              child: ListTile(
                key: Key('calendar.plan.${p.id}'),
                leading: Icon(Icons.event, color: theme.colorScheme.primary),
                title: Text(p.title),
                // 週末の案から作った予定は、3 か所のタイムラインを開ける
                onTap: p.stops.isEmpty
                    ? null
                    : () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => PlanDetailScreen(planId: p.id),
                        ),
                      ),
                subtitle: p.stops.isNotEmpty
                    ? Text(
                        l.weekendFirstStop(
                          p.stops.length - 1,
                          p.stops.first.startsAt,
                          p.stops.first.name,
                        ),
                      )
                    : p.address.isEmpty && p.memo.isEmpty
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
    final l = context.l10n;
    final isSelected = d == selected;
    final isToday = d == today;
    final hasPlan = planDays.contains(d);
    final hasAnniversary = anniversaryDays.contains(d);
    final isBusy = busyDays.contains(d);
    // 読み上げでは、点の意味を言葉で読む (「5月4日(土)、今日、ふたりの予定」)
    final label = [
      formatDate(l, d),
      if (isToday) l.calendarToday,
      if (hasPlan) l.calendarLegendPlan,
      if (hasAnniversary) l.calendarLegendSpecial,
      if (isBusy) l.calendarLegendBusy,
    ].join(l.listSeparator);
    return Semantics(
      label: label,
      button: true,
      selected: isSelected,
      excludeSemantics: true,
      onTap: () => onSelect(d),
      child: InkWell(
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
          // 文字を大きくしても丸からはみ出さないよう、丸の中で縮める
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${d.day}',
                  style: TextStyle(color: isSelected ? scheme.onPrimary : null),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (hasPlan)
                      CalendarDot.plan(
                        isSelected ? scheme.onPrimary : scheme.primary,
                      ),
                    if (hasAnniversary) CalendarDot.plan(scheme.tertiary),
                    if (isBusy)
                      CalendarDot.busy(
                        isSelected ? scheme.onPrimary : scheme.outline,
                        key: Key('calendar.busy.${ymd(d)}'),
                      ),
                  ],
                ),
                // 点がない日も高さをそろえる (日付の位置がずれないように)
                if (!hasPlan && !hasAnniversary && !isBusy)
                  const SizedBox(height: CalendarDot.size),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// カレンダーの点。ふたりの予定・記念日は塗った丸、個人の「予定あり」は輪にする
/// (選んだ日は点がどれも白くなるので、形で見分ける)。
class CalendarDot extends StatelessWidget {
  const CalendarDot.plan(this.color, {super.key}) : hollow = false;
  const CalendarDot.busy(this.color, {super.key}) : hollow = true;

  static const size = 5.0;

  final Color color;
  final bool hollow;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    margin: const EdgeInsets.symmetric(horizontal: 1),
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: hollow ? null : color,
      border: hollow ? Border.all(color: color, width: 1.2) : null,
    ),
  );
}

/// 点の凡例。予定ありは、端末カレンダーの読み取りをオンにした人がいるときだけ出す。
/// 点そのものは読み上げない (日付ごとに意味を読むので)。
class _Legend extends StatelessWidget {
  const _Legend({required this.showBusy});

  final bool showBusy;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final style = Theme.of(context).textTheme.labelSmall
        ?.copyWith(color: scheme.onSurfaceVariant);
    Widget item(Widget dot, String text) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        dot,
        const SizedBox(width: 4),
        Text(text, style: style),
      ],
    );
    return ExcludeSemantics(
      child: Padding(
        key: const Key('calendar.legend'),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: Wrap(
          spacing: 16,
          runSpacing: 4,
          children: [
            item(CalendarDot.plan(scheme.primary), l.calendarLegendPlan),
            item(CalendarDot.plan(scheme.tertiary), l.calendarLegendSpecial),
            if (showBusy)
              item(CalendarDot.busy(scheme.outline), l.calendarLegendBusy),
          ],
        ),
      ),
    );
  }
}
