// 端末カレンダーの予定から、個人の「予定あり」の日を作る (docs/PRODUCT.md「カレンダーの作り方」)。
// 相手に送るのは日付だけ。予定の題名・場所・時刻は使わないし送らない。
import 'models.dart';

/// 端末カレンダーの予定 (日付を決めるのに要るところだけ)。
class CalendarSpan {
  const CalendarSpan({
    required this.start,
    required this.end,
    this.allDay = false,
    this.free = false,
  });

  final DateTime start;

  /// 終わり (含まない)。終日の予定は、最後の日の翌日の 0 時。
  final DateTime end;
  final bool allDay;

  /// 「空き時間」として入れた予定 (予定ありにしない)。
  final bool free;
}

/// これより長い予定 (学期・プロジェクトの期間など) は、予定ありの日にしない。
const maxBusySpanDays = 14;

/// 予定がかかっている日 ([from] から [to] の前日まで)。空き時間の予定と、長すぎる予定は入れない。
/// 0 時ちょうどに終わる予定は、その日を含まない。
Set<DateTime> busyDaysFrom(
  Iterable<CalendarSpan> spans, {
  required DateTime from,
  required DateTime to,
}) {
  final first = dateOnly(from), last = dateOnly(to);
  final out = <DateTime>{};
  for (final s in spans) {
    if (s.free || !s.end.isAfter(s.start)) continue;
    // 終わりは含まないので、0 時ちょうどに終わる予定は前の日まで (終日の予定・夜中に終わる予定)
    final days = <DateTime>[];
    for (
      var d = dateOnly(s.start);
      d.isBefore(s.end) && days.length <= maxBusySpanDays;
      d = DateTime(d.year, d.month, d.day + 1)
    ) {
      days.add(d);
    }
    if (days.length > maxBusySpanDays) continue;
    out.addAll(days.where((d) => !d.isBefore(first) && d.isBefore(last)));
  }
  return out;
}

/// "2024-05-04" ([ymd] の形) を日付にする。形が違えば null (保存データを読むとき)。
DateTime? parseDayKey(Object? v) {
  if (v is! String) return null;
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(v);
  if (m == null) return null;
  final d = DateTime(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
  return ymd(d) == v ? d : null;
}

/// 保存した日付の並び (["2024-05-04", …]) を読む。形の違うものは飛ばす。
Set<DateTime> busyDaysFromJson(Object? v) => {
  for (final e in v is List ? v : const []) ?parseDayKey(e),
};
