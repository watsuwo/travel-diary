// 記念日の計算。付き合った日だけを持ち、表示のときに計算する (設計書「カレンダーの作り方」)。
import 'models.dart';

/// 付き合って何日目か。付き合った日を 1 日目とする。付き合った日より前なら 0。
int daysTogether(DateTime startedOn, DateTime today) {
  final s = dateOnly(startedOn);
  final t = dateOnly(today);
  if (t.isBefore(s)) return 0;
  // 夏時間などで 1 日が 24 時間でない地域でもずれないよう、UTC で数える
  final diff = DateTime.utc(
    t.year,
    t.month,
    t.day,
  ).difference(DateTime.utc(s.year, s.month, s.day)).inDays;
  return diff + 1;
}

/// 記念日の種類。
enum AnniversaryKind { monthly, yearly, hundredDays }

class const Anniversary(
  final DateTime date,
  final AnniversaryKind kind,

  /// monthly: 何か月 (1〜11)、yearly: 何年、hundredDays: 何日 (100・200・300・500・1000 と 1000 の倍数)。
  /// 表示名 (「3か月記念日」「1周年」など) は画面の側で、端末の言語に合わせて作る (ui/labels.dart)。
  final int count,
);

/// startedOn から months か月後の日。その月にその日がなければ月末にする (1/31 → 2/28)。
DateTime addMonthsClamped(DateTime startedOn, int months) {
  final y = startedOn.year + (startedOn.month - 1 + months) ~/ 12;
  final m = (startedOn.month - 1 + months) % 12 + 1;
  final lastDay = DateTime(y, m + 1, 0).day;
  return DateTime(y, m, startedOn.day > lastDay ? lastDay : startedOn.day);
}

/// 月の記念日を出すのは、付き合って 1 年目 (1〜11 か月) だけ。2 年目からは周年と日数の節目だけにする
/// (毎月出すと、カレンダー・ホーム・通知に記念日が多すぎたため。2026-12-20)。
const lastMonthlyAnniversary = 11;

/// 「付き合って◯日目」を出す日数か。100・200・300・500・1000 日と、そのあと 1000 日ごと (2026-12-20。前は 100 日ごと)。
bool isDayMilestone(int days) =>
    const {100, 200, 300, 500}.contains(days) || (days > 0 && days % 1000 == 0);

/// [days] 日目以降 (その日を含む) で、いちばん近い日数の節目。
int nextDayMilestone(int days) {
  for (final m in const [100, 200, 300, 500, 1000]) {
    if (m >= days) return m;
  }
  return ((days + 999) ~/ 1000) * 1000;
}

/// today 以降 (today を含む) で、いちばん近い記念日。同じ日に重なれば、周年 > 月 > 日数の節目の順で選ぶ。
/// 月の記念日は 1 年目だけ ([lastMonthlyAnniversary])、日数は節目だけ ([isDayMilestone])。
Anniversary nextAnniversary(DateTime startedOn, DateTime today) {
  final s = dateOnly(startedOn);
  final t = dateOnly(today);

  Anniversary? monthly;
  for (var i = 1; ; i++) {
    final d = addMonthsClamped(s, i);
    if (d.isBefore(t)) continue;
    if (i % 12 == 0) {
      monthly = Anniversary(d, AnniversaryKind.yearly, i ~/ 12);
      break;
    }
    if (i <= lastMonthlyAnniversary) {
      monthly = Anniversary(d, AnniversaryKind.monthly, i);
      break;
    }
  }

  // 100 日目 = 付き合った日から 99 日後
  final days = daysTogether(s, t);
  final nextHundred = nextDayMilestone(days);
  final hundredDate = DateTime(s.year, s.month, s.day + nextHundred - 1);
  final hundred = Anniversary(
    hundredDate,
    AnniversaryKind.hundredDays,
    nextHundred,
  );

  if (hundred.date.isBefore(monthly.date)) return hundred;
  return monthly;
}

/// today から date まで何日か (同じ日なら 0、過ぎていれば負)。
int daysUntil(DateTime date, DateTime today) {
  final d = dateOnly(date);
  final t = dateOnly(today);
  return DateTime.utc(
    d.year,
    d.month,
    d.day,
  ).difference(DateTime.utc(t.year, t.month, t.day)).inDays;
}
