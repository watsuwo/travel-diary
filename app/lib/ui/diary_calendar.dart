import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/holidays.dart';
import '../domain/models.dart';
import 'date_wheel_sheet.dart';
import 'format.dart';
import 'l10n.dart';
import 'theme.dart';

/// 予定を見るときも、思い出や予定の日を選ぶときも、同じ月の表を使う。
/// 年月は、別のシートを重ねず、このシートの中で月の表を年月のホイールに切り替えて選ぶ (docs/DESIGN.md「06 日付を選ぶ」の「年月の選び方」)。
Future<DateTime?> pickDiaryDate(
  BuildContext context, {
  required DateTime initial,
  required DateTime today,
  required DateTime first,
  required DateTime last,
}) async => (await _pickDiary(
  context,
  initial: initial,
  initialEnd: initial,
  today: today,
  first: first,
  last: last,
  range: false,
))?.$1;

/// 予定の日付を選ぶ。1 日だけでも、続けて別の日を押して何日も続く期間 ([maxPlanDays] 日まで) にもできる
/// (docs/DESIGN.md「07 何日も続く予定」)。初日と最後の日を返す (1 日なら同じ日)。
Future<(DateTime, DateTime)?> pickPlanDates(
  BuildContext context, {
  required DateTime initial,
  required DateTime initialEnd,
  required DateTime today,
  required DateTime first,
  required DateTime last,
}) => _pickDiary(
  context,
  initial: initial,
  initialEnd: initialEnd,
  today: today,
  first: first,
  last: last,
  range: true,
);

Future<(DateTime, DateTime)?> _pickDiary(
  BuildContext context, {
  required DateTime initial,
  required DateTime initialEnd,
  required DateTime today,
  required DateTime first,
  required DateTime last,
  required bool range,
}) {
  final lower = dateOnly(first);
  final upper = dateOnly(last);
  DateTime clamp(DateTime d) {
    final x = dateOnly(d);
    return x.isBefore(lower)
        ? lower
        : x.isAfter(upper)
        ? upper
        : x;
  }

  var selected = clamp(initial);
  var end = clamp(initialEnd);
  if (end.isBefore(selected) ||
      planDayCount(selected, end) > maxPlanDays ||
      !range) {
    end = selected;
  }
  // 押した日を選び、続けて別の日を押したら期間にする。期間を選んだあとに押したら、その日 1 日から選び直す。
  // 開いたときに選んである日 (今日や、選んでいる日) からは期間にしない (行きたい日を押しただけで、今日からの期間になるので)
  var extending = false;
  var month = DateTime(selected.year, selected.month);
  var choosingMonth = false;
  var wheelMonth = month;

  void tap(DateTime d) {
    if (!range || !extending || d == selected) {
      selected = d;
      end = d;
      extending = true;
      return;
    }
    final (a, b) = d.isBefore(selected) ? (d, selected) : (selected, d);
    if (planDayCount(a, b) > maxPlanDays) {
      // 長すぎる期間にはせず、押した日から選び直す
      selected = d;
      end = d;
      return;
    }
    selected = a;
    end = b;
    extending = false;
  }

  return showModalBottomSheet<(DateTime, DateTime)>(
    context: context,
    isScrollControlled: true,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) {
        final l = context.l10n;
        final theme = Theme.of(context);
        final canChooseToday =
            !today.isBefore(lower) && !dateOnly(today).isAfter(upper);
        final multi = end != selected;
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l.planDateLabel,
                        style: theme.textTheme.titleLarge,
                      ),
                    ),
                    IconButton(
                      tooltip: l.commonCloseTooltip,
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                if (choosingMonth) ...[
                  // 月の表を、年月のホイールに切り替える (別のシートは重ねない)
                  Text(
                    l.diaryDateMonthSelect,
                    style: theme.textTheme.titleMedium,
                  ),
                  SizedBox(
                    height: 216,
                    child: WheelTheme(
                      child: CupertinoDatePicker(
                        key: const Key('date.wheel'),
                        mode: CupertinoDatePickerMode.monthYear,
                        initialDateTime: month,
                        minimumDate: DateTime(lower.year, lower.month),
                        maximumDate: DateTime(upper.year, upper.month),
                        onDateTimeChanged: (d) =>
                            wheelMonth = DateTime(d.year, d.month),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    key: const Key('date.done'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                    onPressed: () => setState(() {
                      month = wheelMonth;
                      choosingMonth = false;
                    }),
                    child: Text(l.diaryDateMonthDone),
                  ),
                ] else ...[
                  DiaryMonthHeader(
                    month: month,
                    first: lower,
                    last: upper,
                    onMonth: (m) => setState(() => month = m),
                    onChooseMonth: () => setState(() {
                      wheelMonth = month;
                      choosingMonth = true;
                    }),
                    onToday: canChooseToday
                        ? () => setState(() {
                            tap(dateOnly(today));
                            month = DateTime(today.year, today.month);
                          })
                        : null,
                  ),
                  DiaryMonthGrid(
                    month: month,
                    today: dateOnly(today),
                    selected: selected,
                    rangeEnd: range ? end : null,
                    first: lower,
                    last: upper,
                    onSelect: (d) => setState(() => tap(d)),
                  ),
                  // 予定のときは、選んでいる日 (期間) を言葉でも出す。1 日だけなら、期間にできることを添える
                  if (range)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                      child: Text(
                        multi
                            ? l.planDateRange(
                                formatDate(l, selected),
                                formatDate(l, end),
                              )
                            : l.planRangeHint,
                        key: const Key('diary.date.range'),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: multi
                              ? theme.colorScheme.onSurface
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  FilledButton(
                    key: const Key('diary.date.done'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                    // 1 日だけのときは、選んだ日が見えている月でだけ決められる (別の月を見たまま決めないように)
                    onPressed:
                        multi ||
                            (selected.year == month.year &&
                                selected.month == month.month)
                        ? () => Navigator.pop(context, (selected, end))
                        : null,
                    child: Text(multi ? l.planRangeDone : l.dateWheelDone),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    ),
  );
}

class DiaryMonthHeader extends StatelessWidget {
  const DiaryMonthHeader({
    super.key,
    required this.month,
    required this.onMonth,
    this.onToday,
    this.onChooseMonth,
    this.first,
    this.last,
  });

  final DateTime month;
  final ValueChanged<DateTime> onMonth;

  /// 年月の選び方。なければ年月のホイールのシートを開く。日付を選ぶシートの中では、別のシートを重ねないよう、中で切り替える。
  final VoidCallback? onChooseMonth;
  final VoidCallback? onToday;
  final DateTime? first;
  final DateTime? last;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final prev = DateTime(month.year, month.month - 1);
    final next = DateTime(month.year, month.month + 1);
    final lower = first == null ? null : DateTime(first!.year, first!.month);
    final upper = last == null ? null : DateTime(last!.year, last!.month);
    return Row(
      children: [
        Expanded(
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              key: const Key('diary.month.choose'),
              onPressed:
                  onChooseMonth ??
                  () async {
                    final picked = await pickDateWheel(
                      context,
                      title: l.diaryDateMonthSelect,
                      initial: month,
                      first:
                          lower ??
                          DateTime(month.year < 1900 ? month.year : 1900),
                      last:
                          upper ??
                          DateTime(month.year > 2100 ? month.year : 2100, 12),
                      monthOnly: true,
                    );
                    if (picked != null && context.mounted) {
                      onMonth(DateTime(picked.year, picked.month));
                    }
                  },
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      formatMonth(l, month),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  const Icon(Icons.expand_more, size: 18),
                ],
              ),
            ),
          ),
        ),
        if (onToday != null)
          TextButton(onPressed: onToday, child: Text(l.calendarToday)),
        IconButton(
          tooltip: l.calendarPrevMonth,
          icon: const Icon(Icons.chevron_left),
          onPressed: lower == null || !prev.isBefore(lower)
              ? () => onMonth(prev)
              : null,
        ),
        IconButton(
          tooltip: l.calendarNextMonth,
          icon: const Icon(Icons.chevron_right),
          onPressed: upper == null || !next.isAfter(upper)
              ? () => onMonth(next)
              : null,
        ),
      ],
    );
  }
}

/// 月の表で、予定の日と記念日の日の四角を塗る色。凡例と一覧の頭のアイコンの四角も同じ色にする。
/// 予定は薄い青緑 (`primaryContainer`)、記念日は薄いローズ (`tertiaryContainer`)。docs/DESIGN.md の「色」の表の面を使う。
/// 前は `primary`・`tertiary` を 12% に薄めていたが、`primary` は深い青緑 #173E48 なので、薄めると灰色に見えた (2026-12-10)。
/// 両方ある日は予定の青緑で塗り、印を 2 つ並べる。
Color diaryDayFill(ColorScheme scheme, {bool special = false}) =>
    special ? scheme.tertiaryContainer : scheme.primaryContainer;

class DiaryMonthGrid extends StatelessWidget {
  const DiaryMonthGrid({
    super.key,
    this.first,
    this.last,
    required this.month,
    required this.today,
    required this.selected,
    this.rangeEnd,
    this.planDays = const {},
    this.planStarts,
    this.planLinks = const {},
    this.anniversaryDays = const {},
    this.personalDays = const {},
    required this.onSelect,
  });

  final DateTime month;
  final DateTime today;
  final DateTime selected;

  /// 期間を選んでいるときの最後の日 (予定の日付を選ぶシート)。[selected] からこの日までを選んだ色でつなぐ。
  final DateTime? rangeEnd;
  final DateTime? first;
  final DateTime? last;

  /// ふたりの予定 (と思い出) の日。何日も続く予定は、期間のどの日も入る。
  final Set<DateTime> planDays;

  /// 予定の印 (丸) を付ける日。何日も続く予定は初日だけ。なければ [planDays] のどの日にも付ける。
  final Set<DateTime>? planStarts;

  /// 次の日と同じ予定でつながっている日 (何日も続く予定の、最後の日のほかの日)。塗りを右の日へつないで帯にする。
  final Set<DateTime> planLinks;

  final Set<DateTime> anniversaryDays;

  /// どちらかの個人の予定がある日。四角は塗らず、灰色の輪の印だけを付ける (ふたりの予定と見分ける)。
  final Set<DateTime> personalDays;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l = context.l10n;
    final holidays = holidaysInMonth(month);
    final selectedHoliday = holidays[selected];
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
            primary: false,
            mainAxisExtent: 48,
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
                    holidays,
                  ),
            ],
          ),
          // 選んだ日が祝日なら、名前を 1 行で出す。祝日のある月は、日を選んでも表が跳ねないよう高さを取っておく
          if (holidays.isNotEmpty)
            SizedBox(
              height: 28,
              child: Align(
                alignment: Alignment.centerLeft,
                child: selectedHoliday == null
                    ? null
                    : Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Text(
                          l.calendarHolidayLine(
                            holidayName(l, selectedHoliday),
                          ),
                          key: const Key('calendar.holiday.line'),
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                      ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _cell(
    BuildContext context,
    ColorScheme scheme,
    DateTime d,
    Map<DateTime, Holiday> holidays,
  ) {
    final l = context.l10n;
    final enabled =
        (first == null || !d.isBefore(first!)) &&
        (last == null || !d.isAfter(last!));
    final select = enabled ? () => onSelect(d) : null;
    final end = rangeEnd;
    final isSelected = end == null
        ? d == selected
        : !d.isBefore(selected) && !d.isAfter(end);
    final isToday = d == today;
    final hasPlan = planDays.contains(d);
    final showPlanDot = hasPlan && (planStarts?.contains(d) ?? true);
    // 何日も続く予定と、選んでいる期間は、となりの日へ塗りをつないで帯にする
    final prev = DateTime(d.year, d.month, d.day - 1);
    final (linkLeft, linkRight) = isSelected
        ? end == null
              ? (false, false)
              : (d.isAfter(selected), d.isBefore(end))
        : hasPlan
        ? (planLinks.contains(prev), planLinks.contains(d))
        : (false, false);
    const radius = Radius.circular(AppTheme.radius);
    final hasAnniversary = anniversaryDays.contains(d);
    final hasPersonal = personalDays.contains(d);
    final holiday = holidays[d];
    // 読み上げでは、点の意味を言葉で読む (「5月4日(土)、今日、ふたりの予定」)
    final label = [
      formatDate(l, d),
      if (isToday) l.calendarToday,
      if (holiday != null) l.calendarHolidayLine(holidayName(l, holiday)),
      if (hasPlan) l.calendarLegendPlan,
      if (hasAnniversary) l.calendarLegendSpecial,
      if (hasPersonal) l.calendarLegendPersonal,
    ].join(l.listSeparator);
    return Semantics(
      label: label,
      button: true,
      selected: isSelected,
      enabled: first == null && last == null ? null : enabled,
      excludeSemantics: true,
      onTap: select,
      child: InkWell(
        key: Key('calendar.day.${d.month}-${d.day}'),
        borderRadius: BorderRadius.circular(AppTheme.radius),
        onTap: select,
        child: Container(
          alignment: Alignment.center,
          margin: EdgeInsets.fromLTRB(
            linkLeft ? 0 : 3,
            3,
            linkRight ? 0 : 3,
            3,
          ),
          // 選んだ日はミントに青緑の数字、今日は青緑の線で囲む。
          // 予定の日は薄い青緑、記念日の日は薄いローズで四角を塗り、数字を太くして下に印を付ける (予定は青緑の丸、記念日はローズのひし形)。
          // 前は予定の日だけ塗っていて、記念日と見た目の決まりがそろっていなかった (2026-12-10)
          decoration: BoxDecoration(
            borderRadius: BorderRadius.horizontal(
              left: linkLeft ? Radius.zero : radius,
              right: linkRight ? Radius.zero : radius,
            ),
            color: isSelected
                ? scheme.secondaryContainer
                : hasPlan
                ? diaryDayFill(scheme)
                : hasAnniversary
                ? diaryDayFill(scheme, special: true)
                : null,
            border: isToday && !isSelected
                ? Border.all(color: scheme.primary, width: 1.5)
                : null,
          ),
          // 文字を大きくしても四角からはみ出さないよう、四角の中で縮める
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 日付の数字は、切符の印字と同じ幅の狭い書体 (表の中で桁がそろい、読みやすい)
                Text(
                  '${d.day}',
                  style: AppTheme.numerals(
                    19,
                    color: !enabled
                        ? Theme.of(context).disabledColor
                        : isSelected
                        ? scheme.onSecondaryContainer
                        : hasPlan
                        ? scheme.primary
                        : hasAnniversary
                        ? scheme.tertiary
                        : scheme.onSurface,
                    weight: hasPlan || hasAnniversary || isSelected
                        ? FontWeight.w600
                        : FontWeight.w500,
                  ),
                ),
                // 祝日は、数字の下に短い名前を小さく出す (4 文字ほど。長ければ縮めて、四角の幅に収める)
                if (holiday != null)
                  SizedBox(
                    // 四角の幅に収める (選んだ日の文字が地に溶けないように)
                    width: 36,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        holidayShortName(l, holiday),
                        key: Key('calendar.holiday.${ymd(d)}'),
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          fontSize: 9,
                          height: 1.1,
                          color: !enabled
                              ? Theme.of(context).disabledColor
                              : isSelected
                              ? scheme.onSecondaryContainer
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (showPlanDot)
                      CalendarDot.plan(
                        isSelected
                            ? scheme.onSecondaryContainer
                            : scheme.primary,
                      ),
                    // 記念日の印はローズ。選んだ日は濃い縁を付けて見分ける
                    if (hasAnniversary)
                      CalendarDot.special(
                        scheme.tertiary,
                        outline: isSelected
                            ? scheme.onSecondaryContainer
                            : null,
                      ),
                    // 個人の予定は灰色の輪 (中身は一覧で見る)
                    if (hasPersonal)
                      CalendarDot.personal(
                        isSelected
                            ? scheme.onSecondaryContainer
                            : scheme.onSurfaceVariant,
                      ),
                  ],
                ),
                // 点がない日も高さをそろえる (日付の位置がずれないように)
                if (!showPlanDot && !hasAnniversary && !hasPersonal)
                  const SizedBox(height: CalendarDot.defaultSize),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// カレンダーの印。ふたりの予定は青緑の丸、記念日・誕生日はローズのひし形、個人の予定は灰色の輪
/// (色だけで見分けなくてよいよう、形も変える。選んだ日は印がどれもミントの上の濃い青緑になるので、形で見分ける)。
/// 月の表・凡例・月の一覧・ホームの「今後の予定」で同じ印を使う (2026-12-10。前は予定の日だけ四角を薄く塗り、
/// 凡例も予定だけ面のある四角・記念日は点で、ちぐはぐだった)。
class CalendarDot extends StatelessWidget {
  const CalendarDot.plan(this.color, {super.key, this.size = defaultSize})
    : _shape = _DotShape.circle,
      outline = null;
  const CalendarDot.special(
    this.color, {
    super.key,
    this.outline,
    this.size = defaultSize,
  }) : _shape = _DotShape.diamond;
  const CalendarDot.personal(this.color, {super.key, this.size = defaultSize})
    : _shape = _DotShape.ring,
      outline = null;

  /// 月の表の印の大きさ。
  static const defaultSize = 6.0;

  final Color color;
  final double size;
  final _DotShape _shape;

  /// 印のまわりの縁 (選んだ日の記念日の印。青緑の上でローズが沈まないように)。
  final Color? outline;

  @override
  Widget build(BuildContext context) {
    final ring = outline;
    final box = ring == null ? size : size + 2;
    final shape = switch (_shape) {
      _DotShape.circle => Container(
        width: box,
        height: box,
        decoration: BoxDecoration(shape: BoxShape.circle, color: color),
      ),
      _DotShape.ring => Container(
        width: box,
        height: box,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: color, width: 1.2),
        ),
      ),
      // ひし形は、同じ面積の丸より小さく見えるので、少し大きくする
      _DotShape.diamond => Transform.rotate(
        angle: 0.785398,
        child: Container(
          width: box * 0.86,
          height: box * 0.86,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(1),
            border: ring == null ? null : Border.all(color: ring),
          ),
        ),
      ),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 1),
      child: SizedBox.square(
        dimension: box,
        child: Center(child: shape),
      ),
    );
  }
}

enum _DotShape { circle, diamond, ring }
