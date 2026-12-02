import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/anniversary.dart';
import '../domain/holidays.dart';
import '../domain/models.dart';
import '../domain/planning.dart';
import '../domain/special_days.dart';
import '../state/app_controller.dart';
import 'confirm.dart';
import 'diary_calendar.dart';
import 'format.dart';
import 'l10n.dart';
import 'make_memory_screen.dart';
import 'plan_detail_screen.dart';
import 'plan_sheet.dart';
import 'section_heading.dart';
import 'theme.dart';

/// 07 カレンダー。ふたりの予定と記念日を月の表に出し、その月の予定と記念日を下に並べる。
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

  /// 一覧の日ごとの位置 (月の表で日を押したら、そこまで送る)。
  final _dayKeys = <DateTime, GlobalKey>{};

  GlobalKey _dayKey(DateTime d) => _dayKeys.putIfAbsent(d, GlobalKey.new);

  void _select(DateTime d) {
    setState(() => _selected = d);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _dayKeys[d]?.currentContext;
      if (target != null && target.mounted) {
        Scrollable.ensureVisible(
          target,
          duration: const Duration(milliseconds: 250),
          alignment: 0.1,
        );
      }
    });
  }

  @override
  void initState() {
    super.initState();
    final today = dateOnly(ref.read(clockProvider)());
    _month = DateTime(today.year, today.month);
    _selected = today;
  }

  /// その日の月を開いて、その日を選ぶ (ホームの次のおでかけから)。
  void show(DateTime day) {
    setState(() => _month = DateTime(day.year, day.month));
    _select(dateOnly(day));
  }

  /// 予定を足す (下部タブの画面の追加ボタンから呼ぶ)。日付は選んでいる日から始め、シートの中で変えられる。
  Future<void> addPlan() => showPlanSheet(context, date: _selected);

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
    // 同じ日は、開始時刻の順 (時刻のない予定は最後)
    for (final list in plansByDay.values) {
      list.sort(comparePlans);
    }
    final startedOn = pair.startedOn;
    // 表示している月の記念日 (日付 → その日の記念日)。月の表と、下の一覧の両方に使う
    final anniversaryDays = <DateTime, List<_Special>>{};
    if (startedOn != null) {
      for (final MapEntry(:key, :value) in _anniversariesIn(
        l,
        startedOn,
        _month,
      ).entries) {
        (anniversaryDays[key] ??= []).add((label: value, birthday: false));
      }
    }
    // 付き合った日のほかの記念日 (誕生日など) も同じ色で出す
    for (final MapEntry(:key, :value) in specialDaysInMonth(
      data.specialDays,
      _month,
    ).entries) {
      for (final d in value) {
        (anniversaryDays[key] ??= []).add((
          label: specialDayLabel(l, d, key),
          birthday: d.kind == SpecialDayKind.birthday,
        ));
      }
    }
    // 下の一覧: 表示している月の、予定と記念日の日 (日付順)
    bool inMonth(DateTime d) =>
        d.year == _month.year && d.month == _month.month;
    final listDays = {
      for (final d in plansByDay.keys)
        if (inMonth(d)) d,
      ...anniversaryDays.keys,
    }.toList()..sort();
    final theme = Theme.of(context);
    final doneMemoryPlans = {for (final m in data.memories) m.planId};

    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 88),
        children: [
          // 月の表は白いカードにのせる
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
              child: Column(
                children: [
                  DiaryMonthHeader(
                    month: _month,
                    onMonth: (month) => setState(() {
                      _month = month;
                      _selected =
                          month.year == today.year && month.month == today.month
                          ? today
                          : month;
                    }),
                    onToday: () => setState(() {
                      _month = DateTime(today.year, today.month);
                      _selected = today;
                    }),
                  ),
                  DiaryMonthGrid(
                    month: _month,
                    today: today,
                    selected: _selected,
                    planDays: plansByDay.keys.toSet(),
                    anniversaryDays: anniversaryDays.keys.toSet(),
                    busyDays: data.busyDays,
                    onSelect: _select,
                  ),
                  _Legend(
                    showBusy: data.busy.isNotEmpty,
                    showHoliday: holidaysInMonth(_month).isNotEmpty,
                  ),
                ],
              ),
            ),
          ),
          // 表示している月の予定と記念日を、日付順で並べる
          SectionHeading(l.calendarMonthPlans(formatMonth(l, _month))),
          if (listDays.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                l.calendarNoPlans,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          for (final d in listDays)
            _DayEntries(
              key: _dayKey(d),
              day: d,
              past: d.isBefore(today),
              specials: anniversaryDays[d] ?? const [],
              holiday: holidayOn(d),
              children: [
                for (final p in plansByDay[d] ?? const <Plan>[])
                  _planTile(context, p, today, doneMemoryPlans),
              ],
            ),
        ],
      ),
    );
  }

  /// 予定の 1 行。押すと編集 (案から作った予定は 3 か所のタイムライン)。過ぎた予定には「思い出にする」。
  Widget _planTile(
    BuildContext context,
    Plan p,
    DateTime today,
    Set<String?> doneMemoryPlans,
  ) {
    final l = context.l10n;
    final theme = Theme.of(context);
    return _EntryCard(
      key: Key('calendar.plan.${p.id}'),
      icon: Icons.event,
      tint: theme.colorScheme.primary,
      iconColor: theme.colorScheme.primary,
      // 開始時刻があれば、名前の前に出す
      title: p.startTime == null ? p.title : '${p.startTime}  ${p.title}',
      // 週末の案から作った予定は、3 か所のタイムラインを開ける。ほかの予定は編集のシートを開く
      onTap: p.stops.isEmpty
          ? () => showPlanSheet(context, editing: p)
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
          : p.address.isEmpty
          ? null
          : Text(p.address),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (p.date.isBefore(today.add(const Duration(days: 1))) &&
              !doneMemoryPlans.contains(p.id))
            IconButton(
              tooltip: l.calendarMakeMemoryTooltip,
              icon: const Icon(Icons.add_a_photo_outlined),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => MakeMemoryScreen(fromPlan: p),
                ),
              ),
            ),
          PopupMenuButton<String>(
            key: Key('calendar.more.${p.id}'),
            icon: const Icon(Icons.more_horiz),
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'delete',
                child: Text(l.commonDeleteTooltip),
              ),
            ],
            onSelected: (_) async {
              if (await confirmDelete(
                context,
                title: l.calendarDeletePlanTitle(p.title),
                body: l.calendarDeletePlanConfirm,
              )) {
                if (mounted) {
                  await ref
                      .read(appControllerProvider.notifier)
                      .deletePlan(p.id);
                }
              }
            },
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

/// 一覧の記念日 1 つ (付き合った日からの記念日・誕生日など)。
typedef _Special = ({String label, bool birthday});

/// 一覧の 1 行 (予定と記念日で同じ形)。左に月の表と同じ色で塗った丸いアイコン。
class _EntryCard extends StatelessWidget {
  const _EntryCard({
    super.key,
    required this.icon,
    required this.tint,
    required this.iconColor,
    required this.title,
    this.subtitle,
    this.onTap,
    this.trailing,
  });

  final IconData icon;
  final Color tint;
  final Color iconColor;
  final String title;
  final Widget? subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          radius: 18,
          backgroundColor: tint.withValues(
            alpha: tint == scheme.tertiary ? diarySpecialTint : diaryPlanTint,
          ),
          child: Icon(icon, size: 20, color: iconColor),
        ),
        title: Text(title),
        subtitle: subtitle,
        onTap: onTap,
        trailing: trailing,
      ),
    );
  }
}

/// 一覧の 1 日分。日付の見出しと、記念日・予定を並べる。過ぎた日は日付の見出しを薄くする。
class _DayEntries extends StatelessWidget {
  const _DayEntries({
    super.key,
    required this.day,
    required this.past,
    required this.specials,
    required this.children,
    this.holiday,
  });

  final DateTime day;

  /// この日が祝日なら、その種類 (見出しに名前を添える)。
  final Holiday? holiday;
  final bool past;
  final List<_Special> specials;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final key = ymd(day);
    // 過ぎた日は、カードは薄くせず (くすんで見えるので)、日付の見出しだけを薄くする
    return Container(
      key: Key('calendar.entry.$key'),
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.fromLTRB(4, 6, 4, 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: formatDate(l, day)),
                  // 祝日の名前は青で添える
                  if (holiday != null)
                    TextSpan(
                      text: '${l.listSeparator}${holidayName(l, holiday!)}',
                      style: TextStyle(
                        color: past
                            ? scheme.holiday.withValues(alpha: 0.6)
                            : scheme.holiday,
                      ),
                    ),
                ],
              ),
              style: theme.textTheme.titleSmall?.copyWith(
                color: past
                    ? scheme.onSurfaceVariant.withValues(alpha: 0.6)
                    : scheme.onSurfaceVariant,
              ),
            ),
          ),
          if (specials.isNotEmpty)
            Column(
              key: Key('calendar.special.$key'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final s in specials)
                  _EntryCard(
                    // ハートでは飾らない (DESIGN.md の方針)
                    icon: s.birthday
                        ? Icons.cake_outlined
                        : Icons.flag_outlined,
                    tint: scheme.tertiary,
                    iconColor: scheme.onSurface,
                    title: s.label,
                  ),
              ],
            ),
          ...children,
        ],
      ),
    );
  }
}

/// 点の凡例。予定ありは、端末カレンダーの読み取りをオンにした人がいるときだけ出す。
/// 点そのものは読み上げない (日付ごとに意味を読むので)。
class _Legend extends StatelessWidget {
  const _Legend({required this.showBusy, required this.showHoliday});

  final bool showBusy;
  final bool showHoliday;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final style = Theme.of(context).textTheme.labelSmall
        ?.copyWith(color: scheme.onSurfaceVariant);
    Widget tinted(Color c, double alpha) => Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: c.withValues(alpha: alpha),
      ),
    );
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
            // 予定のある日はテラコッタ、記念日はからしで、日付の丸を薄く塗る
            item(tinted(scheme.primary, diaryPlanTint), l.calendarLegendPlan),
            item(
              tinted(scheme.tertiary, diarySpecialTint),
              l.calendarLegendSpecial,
            ),
            if (showBusy)
              item(CalendarDot.busy(scheme.outline), l.calendarLegendBusy),
            if (showHoliday)
              item(
                CalendarDot.holiday(scheme.holiday),
                l.calendarLegendHoliday,
              ),
          ],
        ),
      ),
    );
  }
}
