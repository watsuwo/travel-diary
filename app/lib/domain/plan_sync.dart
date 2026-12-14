// 予定の同期 (docs/DESIGN.md「07 予定の同期」)。選んだ端末のカレンダーの予定を、ふたりの予定に写し続ける。
// 向きは外→アプリだけ。ここは、読んだ予定といまの予定・前に写した記録から、足す・直す・消すを決めるだけ (読み書きはしない)。
import 'models.dart';
import 'plan_import.dart';

/// 1 回の同期で足す予定の上限。残りは次の同期で足す。
const maxSyncAddsPerRun = 100;

/// 端末のカレンダーから読む範囲 (今日からの日数)。
const syncLookaheadDays = 365;

/// 写した予定の記録 1 つ (端末のカレンダーの予定 → ふたりの予定)。この端末にだけ残す。
class const SyncLink({
  required final String planId,

  /// 元の予定のカレンダー (チェックを外したカレンダーの予定は、消さずに結び付けだけを外す)。
  required final String calendarId,

  /// 前に写したときの元の予定の中身 ([syncFingerprint])。変わっていなければ、アプリで直した内容を残す。
  required final String fingerprint,
}) {
  Map<String, Object?> toJson() => {
    'planId': planId,
    'calendarId': calendarId,
    'fingerprint': fingerprint,
  };

  /// 読めなければ null。
  static SyncLink? fromJson(Object? j) => switch (j) {
    {
      'planId': final String planId,
      'calendarId': final String calendarId,
      'fingerprint': final String fingerprint,
    } =>
      SyncLink(
        planId: planId,
        calendarId: calendarId,
        fingerprint: fingerprint,
      ),
    _ => null,
  };

  @override
  bool operator ==(Object other) =>
      other is SyncLink &&
      other.planId == planId &&
      other.calendarId == calendarId &&
      other.fingerprint == fingerprint;

  @override
  int get hashCode => Object.hash(planId, calendarId, fingerprint);
}

/// 写す項目 (名前・日付・時刻・場所) をつないだもの。どれかが変われば変わる。
String syncFingerprint(ExternalEvent e) => [
  e.title,
  ymd(e.date),
  ymd(e.lastDay),
  e.startTime ?? '',
  e.location,
].join('\u0000');

/// 1 回の同期ですること。
class const PlanSyncResult({
  /// 新しく足す予定。足したら、呼んだ側が [links] に結び付けを足す。
  required final List<ExternalEvent> adds,

  /// 元が変わったので、写す項目を上書きする予定。
  required final List<(Plan, ExternalEvent)> updates,

  /// 元で消された (これからの) 予定。
  required final List<String> deletes,

  /// 同期のあとの記録 ([adds] の分はまだ入っていない)。
  required final Map<String, SyncLink> links,

  /// もう写さない元の予定 (アプリで消した予定)。
  required final Set<String> ignored,
}) {
  bool get changesPlans =>
      adds.isNotEmpty || updates.isNotEmpty || deletes.isNotEmpty;
}

/// 読んだ予定 [events] (選んだカレンダーの、今日から [syncLookaheadDays] 日先まで) と、いまの予定 [plans]、
/// 前の記録 [links]・[ignored] から、することを決める。[selectedCalendars] はいま選んでいて端末にあるカレンダー。
PlanSyncResult planSync({
  required List<ExternalEvent> events,
  required Set<String> selectedCalendars,
  required Map<String, SyncLink> links,
  required Set<String> ignored,
  required List<Plan> plans,
  required DateTime today,
  int maxAdds = maxSyncAddsPerRun,
}) {
  final day = dateOnly(today);
  final planById = {for (final p in plans) p.id: p};
  final linkedPlanIds = {for (final l in links.values) l.planId};
  // 結び付いていない予定 (手で入れた・取り込んだ)。同じ名前・同じ初日なら、足さずに結び付ける
  String sameKey(String title, DateTime date) =>
      '${ymd(date)}\n${title.trim()}';
  final unlinked = <String, Plan>{};
  for (final p in plans) {
    if (!linkedPlanIds.contains(p.id)) {
      unlinked.putIfAbsent(sameKey(p.title, p.date), () => p);
    }
  }

  final adds = <ExternalEvent>[];
  final updates = <(Plan, ExternalEvent)>[];
  final nextLinks = <String, SyncLink>{};
  final nextIgnored = <String>{};
  final seen = <String>{};
  final sorted = [...events]..sort((a, b) => a.date.compareTo(b.date));
  for (final e in sorted) {
    if (e.title.trim().isEmpty || e.dayCount > maxPlanDays) continue;
    if (!seen.add(e.id)) continue;
    if (ignored.contains(e.id)) {
      nextIgnored.add(e.id);
      continue;
    }
    final fingerprint = syncFingerprint(e);
    if (links[e.id] case final link?) {
      final plan = planById[link.planId];
      if (plan == null) {
        // アプリで消した (自分か相手が)。また足さない
        nextIgnored.add(e.id);
        continue;
      }
      if (link.fingerprint != fingerprint) updates.add((plan, e));
      nextLinks[e.id] = SyncLink(
        planId: plan.id,
        calendarId: e.calendarId,
        fingerprint: fingerprint,
      );
      continue;
    }
    if (unlinked.remove(sameKey(e.title, e.date)) case final plan?) {
      nextLinks[e.id] = SyncLink(
        planId: plan.id,
        calendarId: e.calendarId,
        fingerprint: fingerprint,
      );
      continue;
    }
    if (adds.length < maxAdds) adds.add(e);
  }

  // 前に写したのに、今回の元にない予定
  final deletes = <String>[];
  for (final MapEntry(:key, value: link) in links.entries) {
    if (nextLinks.containsKey(key) || nextIgnored.contains(key)) continue;
    final plan = planById[link.planId];
    if (plan == null) continue;
    // チェックを外したカレンダー・過ぎた予定は、消さずに結び付けだけを外す
    if (!selectedCalendars.contains(link.calendarId)) continue;
    if (plan.lastDay.isBefore(day)) continue;
    deletes.add(plan.id);
  }

  return PlanSyncResult(
    adds: adds,
    updates: updates,
    deletes: deletes,
    links: nextLinks,
    ignored: nextIgnored,
  );
}
