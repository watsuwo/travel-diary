// 日本の祝日 (国民の祝日に関する法律)。通信も端末のカレンダーも使わず、決まりから計算する。
// 範囲は 2022〜2099 年 (春分・秋分の日の式が合う範囲。2019〜2021 年の例外 (即位の日・東京五輪での移動) は入れない)。
// 範囲の外は、祝日を出さない (null)。内閣府の一覧 (test/fixtures/holidays_cao_2022_2027.csv) と突き合わせるテストがある。
// 法律が変わったら、直すのはここ (docs/DESIGN.md の「祝日」)。

/// 祝日の種類。名前は画面側 (`holidayName`) が文言から引く。
enum Holiday {
  newYear,
  comingOfAge,
  foundation,
  emperorBirthday,
  vernalEquinox,
  showa,
  constitution,
  greenery,
  children,
  marine,
  mountain,
  respectAged,
  autumnalEquinox,
  sports,
  culture,
  laborThanksgiving,

  /// 祝日が日曜のときの、そのあとの最初の祝日でない日。
  substitute,

  /// 祝日にはさまれた平日。
  citizens,
}

/// 祝日を出せる年の範囲。
const holidayFirstYear = 2022;
const holidayLastYear = 2099;

/// [day] が祝日ならその種類。そうでなければ (範囲の外も) null。
Holiday? holidayOn(DateTime day) =>
    _yearHolidays(day.year)[DateTime(day.year, day.month, day.day)];

/// [month] (その月のどの日でもよい) の祝日。
Map<DateTime, Holiday> holidaysInMonth(DateTime month) => {
  for (final e in _yearHolidays(month.year).entries)
    if (e.key.month == month.month) e.key: e.value,
};

final _cache = <int, Map<DateTime, Holiday>>{};

Map<DateTime, Holiday> _yearHolidays(int year) {
  if (year < holidayFirstYear || year > holidayLastYear) return const {};
  return _cache.putIfAbsent(year, () => _compute(year));
}

Map<DateTime, Holiday> _compute(int year) {
  final base = <DateTime, Holiday>{
    DateTime(year, 1, 1): Holiday.newYear,
    _nthMonday(year, 1, 2): Holiday.comingOfAge,
    DateTime(year, 2, 11): Holiday.foundation,
    DateTime(year, 2, 23): Holiday.emperorBirthday,
    DateTime(year, 3, _equinoxDay(year, 20.8431)): Holiday.vernalEquinox,
    DateTime(year, 4, 29): Holiday.showa,
    DateTime(year, 5, 3): Holiday.constitution,
    DateTime(year, 5, 4): Holiday.greenery,
    DateTime(year, 5, 5): Holiday.children,
    _nthMonday(year, 7, 3): Holiday.marine,
    DateTime(year, 8, 11): Holiday.mountain,
    _nthMonday(year, 9, 3): Holiday.respectAged,
    DateTime(year, 9, _equinoxDay(year, 23.2488)): Holiday.autumnalEquinox,
    _nthMonday(year, 10, 2): Holiday.sports,
    DateTime(year, 11, 3): Holiday.culture,
    DateTime(year, 11, 23): Holiday.laborThanksgiving,
  };
  final result = {...base};
  // 国民の休日: 前の日も次の日も祝日の平日 (日曜は除く。日曜は、次の振替休日にあたる)
  for (final d in base.keys) {
    final next = DateTime(d.year, d.month, d.day + 2);
    final between = DateTime(d.year, d.month, d.day + 1);
    if (base.containsKey(next) &&
        !base.containsKey(between) &&
        between.weekday != DateTime.sunday) {
      result[between] = Holiday.citizens;
    }
  }
  // 振替休日: 祝日が日曜なら、そのあとの最初の祝日でない日
  for (final d in base.keys) {
    if (d.weekday != DateTime.sunday) continue;
    var sub = DateTime(d.year, d.month, d.day + 1);
    while (result.containsKey(sub)) {
      sub = DateTime(sub.year, sub.month, sub.day + 1);
    }
    result[sub] = Holiday.substitute;
  }
  return result;
}

/// [month] 月の第 [n] 月曜日 (ハッピーマンデー)。
DateTime _nthMonday(int year, int month, int n) {
  final first = DateTime(year, month);
  final offset = (DateTime.monday - first.weekday + 7) % 7;
  return DateTime(year, month, 1 + offset + (n - 1) * 7);
}

/// 春分・秋分の日 (1980〜2099 年の近似式。[base] は春分 20.8431・秋分 23.2488)。
int _equinoxDay(int year, double base) =>
    (base + 0.242194 * (year - 1980) - ((year - 1980) ~/ 4)).floor();
