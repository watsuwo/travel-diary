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
}) {
  final lower = dateOnly(first);
  final upper = dateOnly(last);
  var selected = dateOnly(initial);
  if (selected.isBefore(lower)) selected = lower;
  if (selected.isAfter(upper)) selected = upper;
  var month = DateTime(selected.year, selected.month);
  var choosingMonth = false;
  var wheelMonth = month;
  return showModalBottomSheet<DateTime>(
    context: context,
    isScrollControlled: true,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) {
        final l = context.l10n;
        final canChooseToday =
            !today.isBefore(lower) && !dateOnly(today).isAfter(upper);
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
                        style: Theme.of(context).textTheme.titleLarge,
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
                    style: Theme.of(context).textTheme.titleMedium,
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
                            selected = dateOnly(today);
                            month = DateTime(today.year, today.month);
                          })
                        : null,
                  ),
                  DiaryMonthGrid(
                    month: month,
                    today: dateOnly(today),
                    selected: selected,
                    first: lower,
                    last: upper,
                    onSelect: (d) => setState(() => selected = d),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    key: const Key('diary.date.done'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                    onPressed:
                        selected.year == month.year &&
                            selected.month == month.month
                        ? () => Navigator.pop(context, selected)
                        : null,
                    child: Text(l.dateWheelDone),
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
    this.planDays = const {},
    this.anniversaryDays = const {},
    this.busyDays = const {},
    required this.onSelect,
  });

  final DateTime month;
  final DateTime today;
  final DateTime selected;
  final DateTime? first;
  final DateTime? last;
  final Set<DateTime> planDays;

  /// ふたりのどちらかに「予定あり」の日 (端末カレンダー。中身は出さない)。
  final Set<DateTime> busyDays;
  final Set<DateTime> anniversaryDays;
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
    final isSelected = d == selected;
    final isToday = d == today;
    final hasPlan = planDays.contains(d);
    final hasAnniversary = anniversaryDays.contains(d);
    final isBusy = busyDays.contains(d);
    final holiday = holidays[d];
    // 読み上げでは、点の意味を言葉で読む (「5月4日(土)、今日、ふたりの予定」)
    final label = [
      formatDate(l, d),
      if (isToday) l.calendarToday,
      if (holiday != null) l.calendarHolidayLine(holidayName(l, holiday)),
      if (hasPlan) l.calendarLegendPlan,
      if (hasAnniversary) l.calendarLegendSpecial,
      if (isBusy) l.calendarLegendBusy,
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
          margin: const EdgeInsets.all(3),
          // 選んだ日はミントに青緑の数字、今日は青緑の線で囲む。
          // 予定の日は薄い青緑、記念日の日は薄いローズで四角を塗り、数字を太くして下に印を付ける (予定は青緑の丸、記念日はローズのひし形)。
          // 前は予定の日だけ塗っていて、記念日と見た目の決まりがそろっていなかった (2026-12-10)
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppTheme.radius),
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
                    if (hasPlan)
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
                    if (isBusy)
                      CalendarDot.busy(
                        isSelected
                            ? scheme.onSecondaryContainer
                            : scheme.outline,
                        key: Key('calendar.busy.${ymd(d)}'),
                      ),
                  ],
                ),
                // 点がない日も高さをそろえる (日付の位置がずれないように)
                if (!hasPlan && !hasAnniversary && !isBusy)
                  const SizedBox(height: CalendarDot.defaultSize),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// カレンダーの印。ふたりの予定は青緑の丸、記念日・誕生日はローズのひし形、個人の「予定あり」は灰色の輪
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
  const CalendarDot.busy(this.color, {super.key, this.size = defaultSize})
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
