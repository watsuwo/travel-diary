import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/anniversary.dart';
import '../domain/holidays.dart';
import '../domain/models.dart';
import '../domain/planning.dart';
import '../domain/special_days.dart';
import '../state/app_controller.dart';
import 'delete_actions.dart';
import 'diary_calendar.dart';
import 'icon_tile.dart';
import 'format.dart';
import 'l10n.dart';
import 'make_memory_screen.dart';
import 'memory_detail_screen.dart';
import 'memory_photo.dart';
import 'plan_detail_screen.dart';
import 'plan_sheet.dart';
import 'section_heading.dart';
import 'theme.dart';
import 'ticket.dart';
import 'pull_to_refresh.dart';

/// 07 カレンダー。ふたりの予定と記念日を月の表に出し、その月の予定 (と予定から作っていない思い出)・個人の予定・記念日を、分けて下に並べる。
/// 今後の予定はホームに出るので、下の一覧は主に「その月に何をしたか」を振り返るのに使う (docs/DESIGN.md「07 カレンダーの一覧」)。
/// 個人の予定 (どちらか 1 人の予定) は、月の表では灰色の輪で出し、一覧ではふたりの予定と節を分ける (docs/DESIGN.md「07 個人の予定」)。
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

  /// 何日も続く予定の 2 日目からの日 → その予定を出している一覧の日 (月の表で押したら、そこまで送る)。
  var _entryDayOf = <DateTime, DateTime>{};

  void _select(DateTime d) {
    setState(() => _selected = d);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = (_dayKeys[d] ?? _dayKeys[_entryDayOf[d]])?.currentContext;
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
    // 予定は、一覧では 1 か所 (初日。前の月から続く予定は、表示している月の 1 日) に出す。
    // 月の表では、何日も続く予定の期間をどの日も塗り、塗りをつないで帯にする (docs/DESIGN.md「07 何日も続く予定」)
    final monthStart = DateTime(_month.year, _month.month);
    final plansByDay = <DateTime, List<Plan>>{};
    // 個人の予定は、ふたりの予定と一覧を分ける (2026-12-17。混ぜるとおでかけの予定が埋もれた)
    final personalByDay = <DateTime, List<Plan>>{};
    final planDays = <DateTime>{};
    final planLinks = <DateTime>{};
    // 個人の予定の日は、塗らずに灰色の輪だけ (07 個人の予定)
    final personalDays = <DateTime>{};
    final entryDayOf = <DateTime, DateTime>{};
    for (final p in data.plans) {
      final entry = p.date.isBefore(monthStart) && p.covers(monthStart)
          ? monthStart
          : p.date;
      ((p.personal ? personalByDay : plansByDay)[entry] ??= []).add(p);
      final days = p.days;
      if (p.personal) {
        personalDays.addAll(days);
      } else {
        planDays.addAll(days);
      }
      for (final d in days) {
        if (d != p.lastDay && !p.personal) planLinks.add(d);
        if (d != entry) entryDayOf.putIfAbsent(d, () => entry);
      }
    }
    _entryDayOf = entryDayOf;
    // 同じ日は、開始時刻の順 (時刻のない予定は最後)
    for (final list in [...plansByDay.values, ...personalByDay.values]) {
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
    // 下の一覧: 表示している月の、予定の日と記念日の日 (それぞれ日付順)。
    // 予定と記念日は一覧を分ける (2026-12-10。混ぜると見分けにくかった)
    bool inMonth(DateTime d) =>
        d.year == _month.year && d.month == _month.month;
    // 予定から作っていない思い出 (思い出の追加から残したもの) も、その日にしたこととして予定の一覧に並べる。
    // 予定から作った思い出は、予定の行に写真を添える
    final planIds = {for (final p in data.plans) p.id};
    final memoryOfPlan = <String, Memory>{
      for (final m in data.memories)
        if (m.planId case final id? when planIds.contains(id)) id: m,
    };
    final memoriesByDay = <DateTime, List<Memory>>{};
    for (final m in data.memories) {
      if (m.planId != null && planIds.contains(m.planId)) continue;
      // 何日も続いたお出かけは、どの日にも出す (予定と同じ)
      for (final d in m.days) {
        (memoriesByDay[d] ??= []).add(m);
      }
    }
    final outingDays = {
      for (final d in plansByDay.keys)
        if (inMonth(d)) d,
      for (final d in memoriesByDay.keys)
        if (inMonth(d)) d,
    }.toList()..sort();
    final personalListDays = [
      for (final d in personalByDay.keys)
        if (inMonth(d)) d,
    ]..sort();
    final specialDays = anniversaryDays.keys.toList()..sort();
    final theme = Theme.of(context);

    // 左右の余白は 16。幅の狭い端末では、月の表の日のマスが横にも 48 あるよう余白を詰める (4 まで)
    final side = ((MediaQuery.sizeOf(context).width - 48 * 7) / 2).clamp(
      4.0,
      16.0,
    );
    return Scaffold(
      body: PullToRefresh(
        child: ListView(
          physics: refreshPhysics,
          padding: EdgeInsets.fromLTRB(side, 0, side, 88),
          children: [
            // 月の表はカードにのせず、地の上にそのまま置く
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
              // 予定から作っていない思い出の日も、ふたりでおでかけした日として予定と同じに塗る
              planDays: {...planDays, ...memoriesByDay.keys},
              // 丸の印は、予定の初日と思い出の日だけ
              planStarts: {
                for (final p in outings(data.plans)) p.date,
                ...memoriesByDay.keys,
              },
              planLinks: planLinks,
              anniversaryDays: anniversaryDays.keys.toSet(),
              personalDays: personalDays,
              onSelect: _select,
            ),
            const _Legend(),
            // 表示している月の予定と思い出を、日付順で並べる。今後の予定はホームに出るので、
            // ここは主に「その月に何をしたか」を振り返るのに使う (2026-12-10)
            SectionHeading(l.calendarMonthPlans(formatMonth(l, _month))),
            if (outingDays.isEmpty)
              Text(
                l.calendarNoPlans,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              )
            else
              const Divider(),
            for (final d in outingDays)
              _DayEntries(
                // 月の表で日を押したら、その日の予定まで送る
                key: _dayKey(d),
                keyPrefix: 'calendar.entry',
                day: d,
                holiday: holidayOn(d),
                children: [
                  for (final p in plansByDay[d] ?? const <Plan>[])
                    _planTile(context, data, p, today, memoryOfPlan[p.id]),
                  for (final m in memoriesByDay[d] ?? const <Memory>[])
                    _memoryTile(context, data, m),
                ],
              ),
            // その月の個人の予定 (どちらか 1 人の予定)。なければ節ごと出さない
            if (personalListDays.isNotEmpty) ...[
              SectionHeading(l.calendarMonthPersonal(formatMonth(l, _month))),
              const Divider(),
              for (final d in personalListDays)
                _DayEntries(
                  // ふたりの予定のない日は、個人の予定の行まで送る
                  key: outingDays.contains(d) ? null : _dayKey(d),
                  keyPrefix: 'calendar.personal',
                  day: d,
                  holiday: holidayOn(d),
                  children: [
                    for (final p in personalByDay[d]!)
                      _planTile(context, data, p, today, null),
                  ],
                ),
            ],
            // その月の記念日 (付き合った日からの記念日・誕生日など)。なければ節ごと出さない
            if (specialDays.isNotEmpty) ...[
              SectionHeading(l.calendarMonthSpecials(formatMonth(l, _month))),
              const Divider(),
              for (final d in specialDays)
                _DayEntries(
                  // 予定のない日は、記念日の行まで送る
                  key: outingDays.contains(d) || personalListDays.contains(d)
                      ? null
                      : _dayKey(d),
                  keyPrefix: 'calendar.special',
                  day: d,
                  holiday: holidayOn(d),
                  children: [
                    for (final s in anniversaryDays[d]!)
                      _Entry(
                        title: s.label,
                        icon: s.birthday
                            ? Icons.cake_outlined
                            : Icons.flag_outlined,
                        special: true,
                      ),
                  ],
                ),
            ],
          ],
        ),
      ),
    );
  }

  /// 予定の 1 行。頭に行き先のタグのアイコン、下に行き先 (地域か住所。案から作った予定は回る場所)。
  /// 押すと編集 (案から作った予定は 3 か所のタイムライン)。思い出にしてあれば右にその写真 (押すと思い出)、
  /// 過ぎてまだ思い出にしていなければ「思い出にする」。時刻とあと何日は出さない (今後の予定はホームで分かる)。
  Widget _planTile(
    BuildContext context,
    AppData data,
    Plan p,
    DateTime today,
    Memory? memory,
  ) {
    final l = context.l10n;
    final place = p.placeIds.isEmpty ? null : data.placeById(p.placeIds.first);
    // 個人の予定は思い出にしない
    final past =
        !p.personal && p.date.isBefore(today.add(const Duration(days: 1)));
    final trailing = memory != null
        ? _MemoryThumb(
            key: Key('calendar.planMemory.${p.id}'),
            memory: memory,
            onTap: () => _openMemory(context, memory),
          )
        : past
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
      icon: p.personal
          ? Icons.person_outline
          : place == null
          ? Icons.event_outlined
          : placeTagIcon(place.tag),
      personal: p.personal,
      // 押すと予定の詳細を開く (編集と削除はそこの「⋯」)。長押しで削除 (行に「…」は置かない)
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => PlanDetailScreen(planId: p.id)),
      ),
      // 相手の個人の予定は消せない (持ち主だけ)
      onLongPress: p.editableBy(data.uid)
          ? () {
              longPressFeedback();
              confirmDeletePlan(context, ref, p);
            }
          : null,
      // 個人の予定は、だれの予定かを先に。何日も続く予定は、行き先の前に「12月29日(火)まで」
      subtitle: switch ([
        ?personalPlanLabel(l, data, p),
        if (p.multiDay) l.planUntil(formatDate(l, p.lastDay)),
        ?(place?.area?.label ?? (p.address.isEmpty ? null : p.address)),
      ]) {
        [] => null,
        final parts => parts.join(l.listSeparator),
      },
      trailing: trailing,
    );
  }

  /// 予定から作っていない思い出の 1 行。頭に行った場所のタグのアイコン、右に写真。押すと思い出。
  Widget _memoryTile(BuildContext context, AppData data, Memory m) {
    final l = context.l10n;
    final places = [for (final id in m.placeIds) ?data.placeById(id)];
    final place = places.firstOrNull;
    return _Entry(
      key: Key('calendar.memory.${m.id}'),
      title: m.title,
      icon: place == null ? Icons.photo_outlined : placeTagIcon(place.tag),
      // 場所が 1 つで題名と同じなら、代わりに地域を出す
      subtitle:
          memoryPlacesText(l, [
            for (final p in places) p.name,
          ], title: m.title) ??
          place?.area?.label,
      onTap: () => _openMemory(context, m),
      onLongPress: () {
        longPressFeedback();
        confirmDeleteMemory(context, ref, m);
      },
      trailing: m.photos.isEmpty
          ? null
          : _MemoryThumb(memory: m, onTap: () => _openMemory(context, m)),
    );
  }

  void _openMemory(BuildContext context, Memory m) => Navigator.of(context)
      .push(
        MaterialPageRoute<void>(
          builder: (_) => MemoryDetailScreen(memoryId: m.id),
        ),
      );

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

/// 一覧の 1 行 (予定・思い出・記念日で同じ形)。頭に、月の表の日と同じ色で薄く塗った四角とアイコン
/// (予定と思い出は青緑で行き先のタグ、記念日はローズで旗・誕生日はケーキ)、名前と、下の小さな行に行き先。
/// 右に写真か「思い出にする」、押せる行は右端に「›」(2026-12-10。前の版で印と文字だけにしたら寂しかったので、
/// 2026-12-09 より前のアイコンを、丸ではなく月の表の日と同じ四角に入れて戻した)。
class _Entry extends StatelessWidget {
  const _Entry({
    super.key,
    required this.title,
    required this.icon,
    this.special = false,
    this.personal = false,
    this.subtitle,
    this.onTap,
    this.onLongPress,
    this.trailing,
  });

  final String title;
  final IconData icon;

  /// 長押しで消す (確かめてから)。
  final VoidCallback? onLongPress;

  /// 記念日・誕生日の行 (ローズ)。
  final bool special;

  /// 個人の予定の行 (灰色)。
  final bool personal;
  final String? subtitle;
  final VoidCallback? onTap;

  /// 右に置くもの (写真・思い出にする)。
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final body = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            IconTile(icon: icon, special: special, muted: personal),
            const SizedBox(width: 10),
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
                  if (subtitle case final subtitle?)
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            if (trailing case final trailing?) ...[
              const SizedBox(width: 8),
              trailing,
            ],
            if (onTap != null)
              ExcludeSemantics(
                child: Icon(
                  Icons.chevron_right,
                  size: 20,
                  color: scheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
    );
    if (onTap == null) return body;
    return Semantics(
      // 長押しは読み上げでは届きにくいので、操作の一覧にも「削除」を出す
      customSemanticsActions: {
        CustomSemanticsAction(label: context.l10n.commonDeleteTooltip):
            ?onLongPress,
      },
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.radius),
        onTap: onTap,
        onLongPress: onLongPress,
        child: body,
      ),
    );
  }
}

/// 予定から作った思い出の、最初の写真の小さなサムネ (押すと思い出)。写真がなければ写真のアイコン。
class _MemoryThumb extends StatelessWidget {
  const _MemoryThumb({super.key, required this.memory, required this.onTap});

  final Memory memory;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    if (memory.photos.isEmpty) {
      return IconButton(
        tooltip: l.calendarOpenMemoryTooltip,
        icon: const Icon(Icons.photo_outlined),
        onPressed: onTap,
      );
    }
    return Semantics(
      label: l.calendarOpenMemoryTooltip,
      button: true,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(4),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: SizedBox.square(
            dimension: 48,
            child: MemoryPhoto(memory.photos.first),
          ),
        ),
      ),
    );
  }
}

/// 一覧の 1 日分。左に日付 (12.19 と曜日。祝日なら名前を下に)、右に記念日・予定を並べ、下に区切りの線。
/// 過ぎた日も、今日より先の日と同じ色で出す (2026-12-10。前は日付の数字を副文字の色にしていたが、
/// 薄くする理由がなく、月の一覧が読みにくくなっていた。過ぎたことは、あと何日がないことで分かる)。
class _DayEntries extends StatelessWidget {
  const _DayEntries({
    super.key,
    required this.day,
    required this.keyPrefix,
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

  /// 行と祝日の名前の Key の頭 (予定は calendar.entry、個人の予定は calendar.personal、記念日は calendar.special)。
  /// 同じ日がいくつもの一覧に出るので分ける。
  final String keyPrefix;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final key = ymd(day);
    final holidayLabel = holiday == null ? null : holidayName(l, holiday!);
    return Column(
      key: Key('$keyPrefix.$key'),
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
              child: Padding(
                // 右の行の名前と同じ高さに置く
                padding: const EdgeInsets.only(top: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ListDate(day, width: dateWidth),
                    if (holidayLabel != null)
                      SizedBox(
                        width: ListDate.columnWidth(context, dateWidth),
                        child: Text(
                          holidayLabel,
                          key: Key('$keyPrefix.holiday.$key'),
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
                children: children,
              ),
            ),
          ],
        ),
        const Divider(),
      ],
    );
  }
}

/// 点の凡例。
/// 点そのものは読み上げない (日付ごとに意味を読むので)。
class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final style = Theme.of(context).textTheme.labelSmall
        ?.copyWith(color: scheme.onSurfaceVariant);
    // 月の表と同じ形 (薄く塗った四角に印) を、同じ大きさで並べる。予定は青緑、記念日はローズ
    const size = 6.0;
    // 印は四角の真ん中に置く
    Widget swatch(Color fill, Widget mark) => Container(
      width: 16,
      height: 16,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(3),
        color: fill,
      ),
      child: mark,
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
          // 凡例は月の表の真ん中にそろえる (2026-12-10)
          alignment: WrapAlignment.center,
          spacing: 16,
          runSpacing: 4,
          children: [
            item(
              swatch(
                diaryDayFill(scheme),
                CalendarDot.plan(scheme.primary, size: size),
              ),
              l.calendarLegendPlan,
            ),
            item(
              swatch(
                diaryDayFill(scheme, special: true),
                CalendarDot.special(scheme.tertiary, size: size),
              ),
              l.calendarLegendSpecial,
            ),
            item(
              swatch(
                Colors.transparent,
                CalendarDot.personal(scheme.onSurfaceVariant, size: size),
              ),
              l.calendarLegendPersonal,
            ),
          ],
        ),
      ),
    );
  }
}
