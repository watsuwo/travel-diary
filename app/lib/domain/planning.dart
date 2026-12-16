// 予定・行きたい場所の並べ方と、空き日の提案。
import 'anniversary.dart' show daysUntil;
import 'models.dart';

/// 行きたい場所の並び。新しく保存した順。
List<Place> rankPlaces(Iterable<Place> places) =>
    [...places]..sort((a, b) => b.createdAt.compareTo(a.createdAt));

/// ふたりの予定 (おでかけ) だけ。個人の予定は、次のおでかけ・思い出にする？に数えない。
Iterable<Plan> outings(Iterable<Plan> plans) => plans.where((p) => !p.personal);

/// today 以降の、いちばん近い予定 (today を含む。何日も続く予定は、最後の日までは続いている予定として含む)。なければ null。
Plan? nextPlan(Iterable<Plan> plans, DateTime today) {
  final t = dateOnly(today);
  Plan? best;
  for (final p in plans) {
    if (p.endedBefore(t)) continue;
    if (best == null || comparePlans(p, best) < 0) best = p;
  }
  return best;
}

/// 予定まであと何日か。何日も続く予定は、始まってから最後の日までは 0 (今日)。
int planDaysUntil(Plan p, DateTime today) =>
    p.covers(today) ? 0 : daysUntil(p.date, today);

/// 予定の並び: 日付の順、同じ日は開始時刻の順 (時刻のない予定はその日の最後)。
/// 日付も時刻も同じなら、作った時刻の古い順 (先に決めた予定が先)。
int comparePlans(Plan a, Plan b) {
  final d = a.date.compareTo(b.date);
  if (d != 0) return d;
  final byTime = switch ((a.startTime, b.startTime)) {
    (final x?, final y?) => x.compareTo(y),
    (_?, null) => -1,
    (null, _?) => 1,
    _ => 0,
  };
  return byTime != 0 ? byTime : a.createdAt.compareTo(b.createdAt);
}

/// 行きたい場所のこれからの予定 (today を含む、いちばん近いもの)。なければ null。
Plan? upcomingPlanAt(Iterable<Plan> plans, String placeId, DateTime today) =>
    nextPlan(plans.where((p) => p.placeIds.contains(placeId)), today);

/// 行きたい場所の、これからの予定といちばん新しい行った日 ([upcomingPlanAt] と [lastVisitAt] を 1 つにしたもの)。
class PlaceVisit {
  const PlaceVisit({this.upcoming, this.lastVisit});

  /// これからの予定 (今日を含む) のうち、いちばん早いもの。
  final Plan? upcoming;

  /// 行った日 (思い出の日と、過ぎた予定の日。「行かなかった」は除く) のいちばん新しい日。
  final DateTime? lastVisit;

  /// 行った場所 (これからの予定がなく、行ったことがある)。一覧の「行った」に入る。
  bool get visited => upcoming == null && lastVisit != null;

  static const none = PlaceVisit();
}

/// すべての行きたい場所の [PlaceVisit] を、予定と思い出を 1 回ずつ見て求める (場所ごとに全部を見直さない)。
/// 予定も思い出もない場所は入らない ([PlaceVisit.none] として扱う)。
Map<String, PlaceVisit> placeVisits(
  Iterable<Plan> plans,
  Iterable<Memory> memories,
  DateTime today, {
  required Set<String> skipped,
}) {
  final t = dateOnly(today);
  final upcoming = <String, Plan>{};
  final last = <String, DateTime>{};
  void visit(String id, DateTime day) {
    final d = dateOnly(day);
    final prev = last[id];
    if (prev == null || d.isAfter(prev)) last[id] = d;
  }

  for (final p in plans) {
    for (final id in p.placeIds.toSet()) {
      if (!p.endedBefore(t)) {
        final best = upcoming[id];
        if (best == null || comparePlans(p, best) < 0) upcoming[id] = p;
      } else if (!skipped.contains(p.id)) {
        visit(id, p.date);
      }
    }
  }
  for (final m in memories) {
    for (final id in m.placeIds) {
      visit(id, m.date);
    }
  }
  return {
    for (final id in {...upcoming.keys, ...last.keys})
      id: PlaceVisit(upcoming: upcoming[id], lastVisit: last[id]),
  };
}

/// 行きたい場所に行った日 (新しい順、同じ日は 1 つ)。
/// その場所を付けた思い出の日と、過ぎた予定の日 (思い出を作らなくても、予定の日が過ぎたら行ったとみなす)。
/// [skipped] は「行かなかった」を押した予定で、行った日に数えない。
List<DateTime> visitDates(
  Iterable<Plan> plans,
  Iterable<Memory> memories,
  String placeId,
  DateTime today, {
  required Set<String> skipped,
}) {
  final t = dateOnly(today);
  final days = <DateTime>{
    for (final m in memories)
      if (m.placeIds.contains(placeId)) dateOnly(m.date),
    for (final p in plans)
      if (p.placeIds.contains(placeId) &&
          p.endedBefore(t) &&
          !skipped.contains(p.id))
        dateOnly(p.date),
  };
  return days.toList()..sort((a, b) => b.compareTo(a));
}

/// 行きたい場所に最後に行った日 ([visitDates] のいちばん新しい日)。なければ null。
DateTime? lastVisitAt(
  Iterable<Plan> plans,
  Iterable<Memory> memories,
  String placeId,
  DateTime today, {
  required Set<String> skipped,
}) => visitDates(plans, memories, placeId, today, skipped: skipped).firstOrNull;

/// 行きたい場所の、過ぎた予定のうち、まだ思い出にしていない (「行かなかった」も押していない) いちばん新しいもの。
Plan? pastPlanAwaitingMemory(
  Iterable<Plan> plans,
  Iterable<Memory> memories,
  String placeId,
  DateTime today, {
  required Set<String> skipped,
}) {
  final t = dateOnly(today);
  // 予定から作った思い出と、同じ日にこの場所を付けた思い出があれば、思い出にしたとみなす
  final done = {for (final m in memories) m.planId};
  final memoryDays = {
    for (final m in memories)
      if (m.placeIds.contains(placeId)) dateOnly(m.date),
  };
  Plan? best;
  for (final p in plans) {
    if (!p.placeIds.contains(placeId) || !p.endedBefore(t)) continue;
    if (done.contains(p.id) || skipped.contains(p.id)) continue;
    if (p.days.any(memoryDays.contains)) continue;
    if (best == null || p.date.isAfter(best.date)) best = p;
  }
  return best;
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
/// busy は、予定がある日 (ふたりの予定と、どちらかの個人の予定)。
/// 週末だけで見つからなければ (searchDays 日先まで探して)、平日も含めて埋める。
/// [from] があれば、その日から (イベントの会期の始まり。明日より後のときだけ効く)。
/// [until] があれば、その日まで (イベントの会期の終わり)。
List<DateTime> suggestDates(
  DateTime today,
  Set<DateTime> busy, {
  int count = 3,
  int searchDays = 60,
  DateTime? from,
  DateTime? until,
}) {
  final t = dateOnly(today);
  final busyDays = {for (final b in busy) dateOnly(b)};
  bool free(DateTime d) => !busyDays.contains(d);
  // 探し始める日の前の日 (ふつうは今日。会期の始まりが先なら、その前の日)
  final start = from != null && dateOnly(from).isAfter(t)
      ? DateTime(from.year, from.month, from.day - 1)
      : t;

  final days = [
    for (var i = 1; i <= searchDays; i++)
      DateTime(start.year, start.month, start.day + i),
  ].where((d) => until == null || !d.isAfter(dateOnly(until)));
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

/// 「思い出にする？」を出す日数。過ぎた予定は、この日数のあいだだけ催促する (行かなかった予定が残り続けないように)。
const makeMemoryPromptDays = 14;

/// 予定のうち、終わったのにまだ思い出にしていないもの (新しい順)。ホームの「思い出にする？」に出す。
/// 何日も続く予定は、最後の日が過ぎてから。日数も最後の日から数える。
/// [makeMemoryPromptDays] より前の予定と、「行かなかった」を押した予定 ([skipped])、個人の予定は出さない。
List<Plan> plansAwaitingMemory(
  Iterable<Plan> plans,
  Iterable<Memory> memories,
  DateTime today, {
  required Set<String> skipped,
}) {
  final t = dateOnly(today);
  final since = DateTime(t.year, t.month, t.day - makeMemoryPromptDays);
  final done = {for (final m in memories) m.planId};
  return [
    for (final p in outings(plans))
      if (p.endedBefore(t) &&
          !p.lastDay.isBefore(since) &&
          !done.contains(p.id) &&
          !skipped.contains(p.id))
        p,
  ]..sort((a, b) => b.lastDay.compareTo(a.lastDay));
}

/// 懐かしむ思い出の、何前の今日か。
sealed class LookBack {
  const LookBack();
}

class const MonthsAgo(final int months) extends LookBack;

class const YearsAgo(final int years) extends LookBack;

/// 今日に懐かしむ思い出: 1 か月前・半年前・n 年前の同じ日の思い出 (近い順)。
/// 使い始めてまもない時期でも、懐かしむ入口が出るように、年だけでなく月でも見る。
List<({Memory memory, LookBack ago})> lookBackMemories(
  Iterable<Memory> memories,
  DateTime today,
) {
  final t = dateOnly(today);
  final result = <({Memory memory, LookBack ago})>[];
  for (final months in const [1, 6]) {
    final d = DateTime(t.year, t.month - months, t.day);
    // その月にその日がない (3/31 の 1 か月前など) ときは出さない
    if (d.day != t.day) continue;
    for (final m in memories) {
      if (m.date == d) result.add((memory: m, ago: MonthsAgo(months)));
    }
  }
  for (final m in memoriesOnThisDay(memories, t)) {
    result.add((memory: m, ago: YearsAgo(t.year - m.date.year)));
  }
  return result;
}

/// 「思い出から」: 懐かしむ思い出がない日に、1 週間より前の思い出から 1 つ選ぶ (日ごとに変わり、同じ日は同じもの)。
/// なければ null。
Memory? memoryOfTheDay(Iterable<Memory> memories, DateTime today) {
  final t = dateOnly(today);
  final old = [
    for (final m in memories)
      if (t.difference(m.date).inDays > 7) m,
  ]..sort((a, b) => a.id.compareTo(b.id));
  if (old.isEmpty) return null;
  final dayNumber = t.difference(DateTime(2000)).inDays;
  return old[dayNumber % old.length];
}

/// 「あなたの写真も足す？」: 相手がこの 2 週間に残した思い出 (残した順で新しいものから)。[dismissed] は出さない。
/// 思い出の日ではなく残した日で数える (長い旅行を帰ってから残しても、すぐ出なくならないように。2026-12-16)。
List<Memory> partnerMemoriesForPhotos(
  Iterable<Memory> memories,
  String me,
  DateTime today, {
  Set<String> dismissed = const {},
}) {
  final t = dateOnly(today);
  final since = DateTime(t.year, t.month, t.day - makeMemoryPromptDays);
  return [
    for (final m in memories)
      if (m.createdBy != me &&
          !dateOnly(m.createdAt).isBefore(since) &&
          !dismissed.contains(m.id))
        m,
  ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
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
