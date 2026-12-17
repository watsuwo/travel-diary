// 日付の表示。intl の DateFormat に端末の言語 (AppLocalizations.localeName) を渡して作る。
// 日本語は 5月4日(土)・2024年5月4日(土)・2024年5月、英語は Sat, May 4・Sat, May 4, 2024・May 2024。
// 日付の書式のデータは、アプリでは flutter_localizations の delegate が読み込む。
import 'package:intl/intl.dart';

import '../domain/anniversary.dart';
import '../domain/events.dart';
import '../domain/models.dart';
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

/// 予定の日付。1 日なら「12月27日(日)」、何日も続くなら「12月27日(日)〜12月29日(火)」。
String formatPlanDates(AppLocalizations l, Plan p) => p.multiDay
    ? l.planDateRange(formatDate(l, p.date), formatDate(l, p.lastDay))
    : formatDate(l, p.date);

/// 思い出の日付。1 日なら「12月27日(日)」、何日も続いたなら「12月27日(日)〜12月29日(火)」。
/// [withYear] なら初日に年を付ける (2024年12月27日(金)〜12月29日(日))。
String formatMemoryDates(
  AppLocalizations l,
  Memory m, {
  bool withYear = false,
}) {
  final first = withYear
      ? formatDateWithYear(l, m.date)
      : formatDate(l, m.date);
  return m.multiDay ? l.planDateRange(first, formatDate(l, m.lastDay)) : first;
}

/// イベントの会期の短い表し方。1 日だけなら「12月12日(土)だけ」、まだ始まっていなければ「1月8日(金)〜1月30日(土)」
/// (先の月の一覧で、その月のいつまでかも分かるように)、始まっていれば「12月21日(月)まで」。
String eventPeriodLabel(AppLocalizations l, EventItem e, DateTime today) =>
    e.oneDay
    ? l.eventsOnly(formatDate(l, e.startsOn))
    : e.notStartedBy(today)
    ? l.eventsPeriodRange(formatDate(l, e.startsOn), formatDate(l, e.endsOn))
    : l.eventsUntil(formatDate(l, e.endsOn));

/// 思い出の行った場所。名前を「、」でつないで全部出す (2026-12-11。前の「◯◯ほか2か所」は、
/// 名前と「ほか」がくっついて読みにくく、残りの場所も分からなかった)。場所が 1 つで題名と同じなら出さない。
String? memoryPlacesText(
  AppLocalizations l,
  List<String> names, {
  required String title,
}) => switch (names) {
  [] => null,
  [final only] when only == title => null,
  _ => names.join(l.memoryPlaceSeparator),
};

/// 個人の予定の、だれの予定か (「自分の予定」「さきの予定」)。ふたりの予定は null。
String? personalPlanLabel(AppLocalizations l, AppData data, Plan p) =>
    switch (p.owner) {
      null => null,
      final o when o == data.uid => l.planOwnerMe,
      final o => l.planPersonalOf(
        data.pair?.names[o] ?? l.placePartnerFallback,
      ),
    };
