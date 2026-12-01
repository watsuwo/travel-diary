// 日付の表示。intl の DateFormat に端末の言語 (AppLocalizations.localeName) を渡して作る。
// 日本語は 5月4日(土)・2024年5月4日(土)・2024年5月、英語は Sat, May 4・Sat, May 4, 2024・May 2024。
// 日付の書式のデータは、アプリでは flutter_localizations の delegate が読み込む。
import 'package:intl/intl.dart';

import '../domain/anniversary.dart';
import '../domain/weekend.dart';
import '../l10n/app_localizations.dart';

/// 5月4日(土) / Sat, May 4
String formatDate(AppLocalizations l, DateTime d) =>
    DateFormat.MMMEd(l.localeName).format(d);

/// 2024年5月4日(土) / Sat, May 4, 2024
String formatDateWithYear(AppLocalizations l, DateTime d) =>
    DateFormat.yMMMEd(l.localeName).format(d);

/// 曜日を付けない、年のある日付 (誕生日)。1998年5月20日。
String formatBirthday(AppLocalizations l, DateTime d) =>
    DateFormat.yMMMd(l.localeName).format(d);

/// 今年なら 5月4日(土)、ほかの年なら 2024年5月4日(土)。
String formatDateNear(AppLocalizations l, DateTime d, DateTime today) =>
    d.year == today.year ? formatDate(l, d) : formatDateWithYear(l, d);

/// 5月4日(土) 15:00 / Sat, May 4 15:00
String formatDateTime(AppLocalizations l, DateTime d) =>
    DateFormat.MMMEd(l.localeName).add_Hm().format(d);

/// 2024年5月 / May 2024
String formatMonth(AppLocalizations l, DateTime d) =>
    DateFormat.yMMMM(l.localeName).format(d);

/// 今日 / 明日 / あと3日 / 3日前
String formatRelative(AppLocalizations l, DateTime d, DateTime today) {
  final n = daysUntil(d, today);
  return switch (n) {
    0 => l.relativeToday,
    1 => l.relativeTomorrow,
    > 1 => l.relativeInDays(n),
    _ => l.relativeDaysAgo(-n),
  };
}

/// 5月4日(土)・あと3日
String formatDateWithRelative(AppLocalizations l, DateTime d, DateTime today) =>
    l.dateWithRelative(formatDate(l, d), formatRelative(l, d, today));

/// 週末の案の日付と、分かれば天気 (例: 11月30日(土) 晴れ)。
String weekendDateLabel(AppLocalizations l, WeekendSuggestion s) {
  final date = formatDate(l, s.date);
  final w = s.weatherSummary;
  return w == null || w.isEmpty ? date : l.weekendDateWeather(date, w);
}
