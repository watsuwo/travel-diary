// 付き合った日のほかの記念日 (誕生日など) の計算。日付だけを持ち、毎年の分は表示のときに出す。
import 'models.dart';

/// [year] 年の、毎年の記念日の日。2/29 生まれは、うるう年でない年は 2/28 にする。
DateTime _inYear(DateTime date, int year) {
  final last = DateTime(year, date.month + 1, 0).day;
  return DateTime(year, date.month, date.day > last ? last : date.day);
}

/// [day] の記念日が [date] にあたるか。毎年なら月日が同じで、記念日になった年より前でない。
bool fallsOn(SpecialDay day, DateTime date) {
  final d = dateOnly(date);
  if (!day.yearly) return d == dateOnly(day.date);
  return d.year >= day.date.year && _inYear(day.date, d.year) == d;
}

/// [date] にあたる年数 (誕生日なら年齢、記念日なら周年)。くり返さないものは 0。
int yearsOn(SpecialDay day, DateTime date) =>
    day.yearly ? date.year - day.date.year : 0;

/// [today] 以降 (今日を含む) で、いちばん近い日。くり返さずに過ぎたものは null。
DateTime? nextOccurrence(SpecialDay day, DateTime today) {
  final t = dateOnly(today);
  final first = dateOnly(day.date);
  if (!day.yearly) return first.isBefore(t) ? null : first;
  if (t.isBefore(first)) return first;
  final thisYear = _inYear(first, t.year);
  return thisYear.isBefore(t) ? _inYear(first, t.year + 1) : thisYear;
}

/// その月にある記念日 (日付 → その日の記念日)。
Map<DateTime, List<SpecialDay>> specialDaysInMonth(
  List<SpecialDay> days,
  DateTime month,
) {
  final result = <DateTime, List<SpecialDay>>{};
  final last = DateTime(month.year, month.month + 1, 0).day;
  for (var n = 1; n <= last; n++) {
    final d = DateTime(month.year, month.month, n);
    for (final day in days) {
      if (fallsOn(day, d)) (result[d] ??= []).add(day);
    }
  }
  return result;
}

/// いちばん近い記念日 ([today] 以降)。なければ null。同じ日なら先に登録した順。
({SpecialDay day, DateTime date})? nextSpecialDay(
  List<SpecialDay> days,
  DateTime today,
) {
  ({SpecialDay day, DateTime date})? best;
  for (final day in days) {
    final date = nextOccurrence(day, today);
    if (date == null) continue;
    if (best == null || date.isBefore(best.date)) best = (day: day, date: date);
  }
  return best;
}

/// [uid] の人の誕生日 (その人が登録したもの)。なければ null。
SpecialDay? birthdayOf(List<SpecialDay> days, String uid) {
  for (final d in days) {
    if (d.kind == SpecialDayKind.birthday && d.createdBy == uid) return d;
  }
  return null;
}
