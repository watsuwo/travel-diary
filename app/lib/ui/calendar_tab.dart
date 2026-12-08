import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/anniversary.dart';
import '../domain/holidays.dart';
import '../domain/models.dart';
import '../domain/planning.dart';
import '../domain/special_days.dart';
import '../state/app_controller.dart';
import 'diary_calendar.dart';
import 'format.dart';
import 'l10n.dart';
import 'make_memory_screen.dart';
import 'plan_detail_screen.dart';
import 'plan_sheet.dart';
import 'section_heading.dart';
import 'theme.dart';
import 'ticket.dart';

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

    // 左右の余白は 16。幅の狭い端末では、月の表の日のマスが横にも 48 あるよう余白を詰める (4 まで)
    final side = ((MediaQuery.sizeOf(context).width - 48 * 7) / 2).clamp(
      4.0,
      16.0,
    );
    return Scaffold(
      body: ListView(
        padding: EdgeInsets.fromLTRB(side, 0, side, 88),
        children: [
          // 月の表はカードにのせず、地の上にそのまま置く
          DiaryMonthHeader(
            month: _month,
            onMonth: (month) => setState(() {
              _month = month;
              _selected = month.year == today.year && month.month == today.month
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
          _Legend(showBusy: data.busy.isNotEmpty),
          // 表示している月の予定と記念日を、日付順で並べる
          SectionHeading(l.calendarMonthPlans(formatMonth(l, _month))),
          if (listDays.isEmpty)
            Text(
              l.calendarNoPlans,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            )
          else
            const Divider(),
          for (final d in listDays)
            _DayEntries(
              key: _dayKey(d),
              day: d,
              past: d.isBefore(today),
              holiday: holidayOn(d),
              specials: [
                for (final (i, s) in (anniversaryDays[d] ?? const []).indexed)
                  _Entry(
                    title: s.label,
                    // ハートでは飾らない (DESIGN.md の方針)。印は丸の面で囲まず、朱の小さな印だけ
                    marker: s.birthday
                        ? Icons.cake_outlined
                        : Icons.flag_outlined,
                    // あと何日は、その日のはじめの行にだけ出す
                    trailing: [if (i == 0) ?_daysLeftOf(d, today)],
                  ),
              ],
              children: [
                for (final (i, p) in (plansByDay[d] ?? const <Plan>[]).indexed)
                  _planTile(
                    context,
                    p,
                    today,
                    doneMemoryPlans,
                    first: i == 0 && (anniversaryDays[d] ?? const []).isEmpty,
                  ),
              ],
            ),
        ],
      ),
    );
  }

  static bool _canMakeMemory(
    Plan p,
    DateTime today,
    Set<String?> doneMemoryPlans,
  ) =>
      p.date.isBefore(today.add(const Duration(days: 1))) &&
      !doneMemoryPlans.contains(p.id);

  static Widget? _daysLeftOf(DateTime day, DateTime today) {
    final n = _daysLeft(day, today);
    return n == null ? null : DaysLeft(n);
  }

  /// これからの日だけ、あと何日を出す (過ぎた日は出さない)。
  static int? _daysLeft(DateTime day, DateTime today) {
    final n = daysUntil(day, today);
    return n < 0 ? null : n;
  }

  /// 予定の 1 行。押すと編集 (案から作った予定は 3 か所のタイムライン)。過ぎた予定には「思い出にする」。
  /// [first] はその日のはじめの行 (あと何日を出す)。
  Widget _planTile(
    BuildContext context,
    Plan p,
    DateTime today,
    Set<String?> doneMemoryPlans, {
    required bool first,
  }) {
    final l = context.l10n;
    final daysLeft = first ? _daysLeftOf(p.date, today) : null;
    final makeMemory = _canMakeMemory(p, today, doneMemoryPlans)
        ? IconButton(
            tooltip: l.calendarMakeMemoryTooltip,
            icon: const Icon(Icons.add_a_photo_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => MakeMemoryScreen(fromPlan: p),
              ),
            ),
          )
        : null;
    return _Entry(
      key: Key('calendar.plan.${p.id}'),
      title: p.title,
      time: p.startTime,
      // 週末の案から作った予定は、3 か所のタイムラインを開ける。ほかの予定は編集のシートを開く
      // (削除はどちらの画面からも。行に「…」は置かない)
      onTap: p.stops.isEmpty
          ? () => showPlanSheet(context, editing: p)
          : () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => PlanDetailScreen(planId: p.id),
              ),
            ),
      subtitle: p.stops.isNotEmpty
          ? l.weekendFirstStop(
              p.stops.length - 1,
              p.stops.first.startsAt,
              p.stops.first.name,
            )
          : p.address.isEmpty
          ? null
          : p.address,
      trailing: [?daysLeft, ?makeMemory],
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

/// 一覧の 1 行 (予定と記念日で同じ形)。名前を主にし、下の小さな行に時刻と場所 (記念日は朱の印と「記念日」)、
/// 右にあと何日 (過ぎた予定は思い出にする)、押せる予定の行は右端に「›」。列を細かく分けず、どの行も名前の始まりがそろう
/// (2026-12-09。前は時刻・印・その他・あと何日を列に分けていて、見づらかった)。
class _Entry extends StatelessWidget {
  const _Entry({
    super.key,
    required this.title,
    this.time,
    this.marker,
    this.subtitle,
    this.onTap,
    this.trailing = const [],
  });

  final String title;

  /// 開始時刻 ("10:00")。下の小さな行の頭に出す。
  final String? time;

  /// 記念日の印 (朱の旗・誕生日のケーキ)。下の小さな行に「記念日」と出す。
  final IconData? marker;
  final String? subtitle;
  final VoidCallback? onTap;

  /// 右に置くもの (あと何日・思い出にする)。
  final List<Widget> trailing;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final small = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    final second = <Widget>[
      if (marker case final marker?) ...[
        ExcludeSemantics(child: Icon(marker, size: 14, color: scheme.tertiary)),
        const SizedBox(width: 4),
        Text(l.calendarLegendSpecial, style: small),
      ],
      if (time case final time?) ...[
        Text(
          time,
          style: AppTheme.numerals(
            15,
            color: scheme.onSurface,
            weight: FontWeight.w600,
          ),
        ),
        if (subtitle != null) const SizedBox(width: 8),
      ],
      if (subtitle case final subtitle?)
        Flexible(
          child: Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: small,
          ),
        ),
    ];
    final body = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: kMinInteractiveDimension),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w500,
                      color: scheme.onSurface,
                    ),
                  ),
                  if (second.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: second,
                      ),
                    ),
                ],
              ),
            ),
            if (trailing.isNotEmpty) ...[const SizedBox(width: 8), ...trailing],
            // 押せる行 (予定) だけ「›」(ホームの「これから」と同じ)。記念日の行も同じ幅を空け、あと何日の位置をそろえる
            SizedBox(
              width: 20,
              child: onTap == null
                  ? null
                  : ExcludeSemantics(
                      child: Icon(
                        Icons.chevron_right,
                        size: 20,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
    if (onTap == null) return body;
    return InkWell(
      borderRadius: BorderRadius.circular(AppTheme.radius),
      onTap: onTap,
      child: body,
    );
  }
}

/// 一覧の 1 日分。左に日付 (12.19 と曜日。祝日なら名前を下に)、右に記念日・予定を並べ、下に区切りの線。
/// 過ぎた日は、行は薄くせず (くすんで見えるので)、左の日付の数字だけを副文字の色にする。
class _DayEntries extends StatelessWidget {
  const _DayEntries({
    super.key,
    required this.day,
    required this.past,
    required this.specials,
    required this.children,
    this.holiday,
  });

  /// 左の日付の列の幅 (文字を大きくしたときは、日付を縮めて収める)。
  static const dateWidth = 66.0;

  /// 日付の列と右の行のあいだ。
  static const gap = 10.0;

  final DateTime day;

  /// この日が祝日なら、その種類 (日付の下に名前を添える)。
  final Holiday? holiday;
  final bool past;
  final List<Widget> specials;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final key = ymd(day);
    final holidayLabel = holiday == null ? null : holidayName(l, holiday!);
    return Column(
      key: Key('calendar.entry.$key'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 日付は、読み上げでは「5月3日(金)・憲法記念日」と読む
            Semantics(
              label: holidayLabel == null
                  ? formatDate(l, day)
                  : '${formatDate(l, day)}${l.listSeparator}$holidayLabel',
              excludeSemantics: true,
              // 過ぎた日は、日付の数字を副文字の色に (薄くすると文字のコントラストが足りなくなる)
              child: Padding(
                // 右の行の名前と同じ高さに置く
                padding: const EdgeInsets.only(top: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ListDate(day, width: dateWidth, muted: past),
                    if (holidayLabel != null)
                      SizedBox(
                        width: ListDate.columnWidth(context, dateWidth),
                        child: Text(
                          holidayLabel,
                          key: Key('calendar.entry.holiday.$key'),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: gap),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (specials.isNotEmpty)
                    Column(
                      key: Key('calendar.special.$key'),
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: specials,
                    ),
                  ...children,
                ],
              ),
            ),
          ],
        ),
        const Divider(),
      ],
    );
  }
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
    // 予定のある日は、月の表と同じく四角を薄い藍で塗る。記念日は朱の点
    final planSwatch = Container(
      width: 14,
      height: 14,
      alignment: Alignment.bottomCenter,
      padding: const EdgeInsets.only(bottom: 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(3),
        color: scheme.primary.withValues(alpha: diaryPlanTint),
      ),
      child: CalendarDot.plan(scheme.primary),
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
            item(planSwatch, l.calendarLegendPlan),
            item(CalendarDot.plan(scheme.tertiary), l.calendarLegendSpecial),
            if (showBusy)
              item(CalendarDot.busy(scheme.outline), l.calendarLegendBusy),
          ],
        ),
      ),
    );
  }
}
