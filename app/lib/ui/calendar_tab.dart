import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/anniversary.dart';
import '../domain/models.dart';
import '../domain/planning.dart';
import '../domain/special_days.dart';
import '../state/app_controller.dart';
import 'confirm.dart';
import 'format.dart';
import 'l10n.dart';
import 'make_memory_screen.dart';
import 'plan_detail_screen.dart';
import 'plan_sheet.dart';
import 'section_heading.dart';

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

  /// 月の表で日を押したか (押した日に予定も記念日もなければ、一覧の上にそう出す)。
  var _picked = false;

  /// 一覧の日ごとの位置 (月の表で日を押したら、そこまで送る)。
  final _dayKeys = <DateTime, GlobalKey>{};

  GlobalKey _dayKey(DateTime d) => _dayKeys.putIfAbsent(d, GlobalKey.new);

  void _select(DateTime d) {
    setState(() {
      _selected = d;
      _picked = true;
    });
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
    // 表示している月と、その次の月の記念日 (日付 → その日の記念日)。月の表と、下の一覧の両方に使う
    final nextMonth = DateTime(_month.year, _month.month + 1);
    final anniversaryDays = <DateTime, List<_Special>>{};
    for (final month in [_month, nextMonth]) {
      if (startedOn != null) {
        for (final MapEntry(:key, :value) in _anniversariesIn(
          l,
          startedOn,
          month,
        ).entries) {
          (anniversaryDays[key] ??= []).add((label: value, birthday: false));
        }
      }
      // 付き合った日のほかの記念日 (誕生日など) も同じ色で出す
      for (final MapEntry(:key, :value) in specialDaysInMonth(
        data.specialDays,
        month,
      ).entries) {
        for (final d in value) {
          (anniversaryDays[key] ??= []).add((
            label: specialDayLabel(l, d, key),
            birthday: d.kind == SpecialDayKind.birthday,
          ));
        }
      }
    }
    // 下の一覧: 表示している月と次の月の、予定と記念日の日 (日付順)
    final listEnd = DateTime(_month.year, _month.month + 2);
    bool inList(DateTime d) => !d.isBefore(_month) && d.isBefore(listEnd);
    final listDays = {
      for (final d in plansByDay.keys)
        if (inList(d)) d,
      for (final d in anniversaryDays.keys)
        if (inList(d)) d,
    }.toList()..sort();
    final selectedEmpty =
        _picked &&
        !plansByDay.containsKey(_selected) &&
        !anniversaryDays.containsKey(_selected);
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
                    onSelect: _select,
                  ),
                  _Legend(showBusy: data.busy.isNotEmpty),
                ],
              ),
            ),
          ),
          // 押した日に予定も記念日もなければ、そう出す (その日に足すのは右下の追加ボタンから)
          if (selectedEmpty) ...[
            SectionHeading(formatDate(l, _selected)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                l.calendarNoPlans,
                key: const Key('calendar.dayEmpty'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
          // 表示している月と次の月の予定と記念日を、月ごとに日付順で並べる
          for (final month in [_month, nextMonth]) ...[
            SectionHeading(l.calendarMonthPlans(formatMonth(l, month))),
            if (!listDays.any(
              (d) => d.year == month.year && d.month == month.month,
            ))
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
              if (d.year == month.year && d.month == month.month)
                _DayEntries(
                  key: _dayKey(d),
                  day: d,
                  past: d.isBefore(today),
                  selected: d == _selected,
                  specials: anniversaryDays[d] ?? const [],
                  children: [
                    for (final p in plansByDay[d] ?? const <Plan>[])
                      _planTile(context, p, today, doneMemoryPlans),
                  ],
                ),
          ],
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
              icon: const Icon(Icons.add_a_photo_outlined),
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
                await ref.read(appControllerProvider.notifier).deletePlan(p.id);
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

/// 月の表の日の丸を塗る濃さ。からしは薄いと見えにくいので、テラコッタより濃くする。
const _planTint = 0.16;
const _specialTint = 0.28;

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
            alpha: tint == scheme.tertiary ? _specialTint : _planTint,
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

/// 一覧の 1 日分。日付の見出しと、記念日・予定を並べる。過ぎた日は薄く、押した日は線で囲む。
class _DayEntries extends StatelessWidget {
  const _DayEntries({
    super.key,
    required this.day,
    required this.past,
    required this.selected,
    required this.specials,
    required this.children,
  });

  final DateTime day;
  final bool past;
  final bool selected;
  final List<_Special> specials;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final key = ymd(day);
    return Opacity(
      opacity: past ? 0.6 : 1,
      child: Container(
        key: Key('calendar.entry.$key'),
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsets.fromLTRB(4, 6, 4, 2),
        decoration: selected
            ? BoxDecoration(
                border: Border.all(color: scheme.primary, width: 1.5),
                borderRadius: BorderRadius.circular(16),
              )
            : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
              child: Text(
                formatDate(l, day),
                style: theme.textTheme.titleSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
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
      ),
    );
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
          // 予定のある日は丸ごと薄いテラコッタ、記念日は薄いからしで塗り、日付を太くする
          // (点だけでは見落としやすいため)。両方ある日は予定の色。
          // 選んだ日はテラコッタで塗りつぶし、今日は線で囲む
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isSelected
                ? scheme.primary
                : hasPlan
                ? scheme.primary.withValues(alpha: _planTint)
                : hasAnniversary
                ? scheme.tertiary.withValues(alpha: _specialTint)
                : null,
            border: isToday && !isSelected
                ? Border.all(color: scheme.primary, width: 1.5)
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
                  style: TextStyle(
                    color: isSelected
                        ? scheme.onPrimary
                        : hasPlan
                        ? scheme.primary
                        : null,
                    fontWeight: hasPlan || hasAnniversary || isSelected
                        ? FontWeight.w700
                        : null,
                  ),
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
            item(tinted(scheme.primary, _planTint), l.calendarLegendPlan),
            item(
              tinted(scheme.tertiary, _specialTint),
              l.calendarLegendSpecial,
            ),
            if (showBusy)
              item(CalendarDot.busy(scheme.outline), l.calendarLegendBusy),
          ],
        ),
      ),
    );
  }
}
