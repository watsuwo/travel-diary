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

class Anniversary {
  const Anniversary(this.date, this.kind, this.count);

  final DateTime date;
  final AnniversaryKind kind;

  /// monthly: 何か月、yearly: 何年、hundredDays: 何日 (100 の倍数)。
  final int count;

  String get label => switch (kind) {
    AnniversaryKind.yearly => '$count周年',
    AnniversaryKind.monthly => '$countか月記念日',
    AnniversaryKind.hundredDays => '$count日目',
  };
}

/// startedOn から months か月後の日。その月にその日がなければ月末にする (1/31 → 2/28)。
DateTime addMonthsClamped(DateTime startedOn, int months) {
  final y = startedOn.year + (startedOn.month - 1 + months) ~/ 12;
  final m = (startedOn.month - 1 + months) % 12 + 1;
  final lastDay = DateTime(y, m + 1, 0).day;
  return DateTime(y, m, startedOn.day > lastDay ? lastDay : startedOn.day);
}

/// today 以降 (today を含む) で、いちばん近い記念日。同じ日に重なれば、周年 > 月 > 100 日の順で選ぶ。
Anniversary nextAnniversary(DateTime startedOn, DateTime today) {
  final s = dateOnly(startedOn);
  final t = dateOnly(today);

  Anniversary? monthly;
  for (var i = 1; ; i++) {
    final d = addMonthsClamped(s, i);
    if (!d.isBefore(t)) {
      monthly = i % 12 == 0
          ? Anniversary(d, AnniversaryKind.yearly, i ~/ 12)
          : Anniversary(d, AnniversaryKind.monthly, i);
      break;
    }
  }

  // 100 日目 = 付き合った日から 99 日後
  final days = daysTogether(s, t);
  final nextHundred = days <= 0 ? 100 : ((days + 99) ~/ 100) * 100;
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
