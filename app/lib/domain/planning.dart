// 予定・行きたい場所の並べ方と、空き日の提案。
import 'models.dart';

/// 行きたい場所の並び。ふたりともハートした (マッチ) 場所を上に固定し、そのあとはハートの数、新しい順。
List<Place> rankPlaces(Iterable<Place> places, Pair? pair) {
  final list = [...places];
  int score(Place p) =>
      (pair != null && p.isMatchedIn(pair) ? 1000 : 0) + p.hearts.length;
  list.sort((a, b) {
    final s = score(b).compareTo(score(a));
    return s != 0 ? s : b.createdAt.compareTo(a.createdAt);
  });
  return list;
}

/// today 以降の、いちばん近い予定 (today を含む)。なければ null。
Plan? nextPlan(Iterable<Plan> plans, DateTime today) {
  final t = dateOnly(today);
  Plan? best;
  for (final p in plans) {
    if (p.date.isBefore(t)) continue;
    if (best == null || p.date.isBefore(best.date)) best = p;
  }
  return best;
}

/// 行きたい場所のこれからの予定 (today を含む、いちばん近いもの)。なければ null。
Plan? upcomingPlanAt(Iterable<Plan> plans, String placeId, DateTime today) =>
    nextPlan(plans.where((p) => p.placeId == placeId), today);

/// 行きたい場所で残した思い出のうち、いちばん新しい日。なければ null。
DateTime? lastVisitAt(Iterable<Memory> memories, String placeId) {
  DateTime? last;
  for (final m in memories) {
    if (!m.placeIds.contains(placeId)) continue;
    if (last == null || m.date.isAfter(last)) last = m.date;
  }
  return last;
}

/// 同じ場所がもう保存されているか (名前は前後の空白と大文字・小文字を無視、URL は空でなければ一致)。
Place? findSamePlace(
  Iterable<Place> places, {
  required String name,
  String url = '',
}) {
  String norm(String s) => s.trim().toLowerCase();
  final n = norm(name);
  final u = url.trim();
  for (final p in places) {
    if (norm(p.name) == n || (u.isNotEmpty && p.url.trim() == u)) return p;
  }
  return null;
}

/// 予定の候補日。today の翌日から、週末 (土日) で予定が入っていない日を count 個。
/// busy は、ふたりのどちらかに予定がある日 (ふたりの予定・個人の「予定あり」)。
/// 週末だけで見つからなければ (searchDays 日先まで探して)、平日も含めて埋める。
List<DateTime> suggestDates(
  DateTime today,
  Set<DateTime> busy, {
  int count = 3,
  int searchDays = 60,
}) {
  final t = dateOnly(today);
  final busyDays = {for (final b in busy) dateOnly(b)};
  bool free(DateTime d) => !busyDays.contains(d);

  final days = [
    for (var i = 1; i <= searchDays; i++) DateTime(t.year, t.month, t.day + i),
  ];
  final result = <DateTime>[
    for (final d in days)
      if ((d.weekday == DateTime.saturday || d.weekday == DateTime.sunday) &&
          free(d))
        d,
  ].take(count).toList();
  if (result.length < count) {
    for (final d in days) {
      if (result.length >= count) break;
      if (free(d) && !result.contains(d)) result.add(d);
    }
    result.sort();
  }
  return result;
}

/// 予定のうち、終わったのにまだ思い出にしていないもの (新しい順)。ホームの「思い出にする？」に出す。
List<Plan> plansAwaitingMemory(
  Iterable<Plan> plans,
  Iterable<Memory> memories,
  DateTime today,
) {
  final t = dateOnly(today);
  final done = {for (final m in memories) m.planId};
  return [
    for (final p in plans)
      if (p.date.isBefore(t) && !done.contains(p.id)) p,
  ]..sort((a, b) => b.date.compareTo(a.date));
}

/// 「1年前の今日」: ちょうど n 年前の同じ月日の思い出 (新しい年から)。2/29 の思い出は、うるう年でない年は 2/28 に出す。
List<Memory> memoriesOnThisDay(Iterable<Memory> memories, DateTime today) {
  final t = dateOnly(today);
  bool sameDay(DateTime d) {
    if (d.year >= t.year) return false;
    if (d.month == 2 && d.day == 29) {
      final leap = DateTime(t.year, 2, 29).month == 2;
      return t.month == 2 && t.day == (leap ? 29 : 28);
    }
    return d.month == t.month && d.day == t.day;
  }

  return [
    for (final m in memories)
      if (sameDay(m.date)) m,
  ]..sort((a, b) => b.date.compareTo(a.date));
}
