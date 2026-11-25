// 日付の表示。日本語だけ (多言語にするときは intl の DateFormat と .arb に移す)。
import '../domain/anniversary.dart';

const _weekdays = ['月', '火', '水', '木', '金', '土', '日'];

/// 5月4日(土)
String formatDate(DateTime d) =>
    '${d.month}月${d.day}日(${_weekdays[d.weekday - 1]})';

/// 2024年5月4日(土)
String formatDateWithYear(DateTime d) => '${d.year}年${formatDate(d)}';

/// 2024年5月
String formatMonth(DateTime d) => '${d.year}年${d.month}月';

/// 今日 / 明日 / あと3日 / 3日前
String formatRelative(DateTime d, DateTime today) {
  final n = daysUntil(d, today);
  return switch (n) {
    0 => '今日',
    1 => '明日',
    > 1 => 'あと$n日',
    _ => '${-n}日前',
  };
}
