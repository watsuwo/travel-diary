// 予定の同期 (docs/DESIGN.md「07 予定の同期」)。選んだ端末のカレンダーの予定を、開いたとき・戻ってきたときに
// ふたりの予定に写す。向きは外→アプリだけで、端末のカレンダーには書かない。
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/device_calendar_source.dart';
import '../data/plan_sync_store.dart';
import '../domain/models.dart';
import '../domain/plan_sync.dart';
import 'app_controller.dart';

final planSyncProvider = NotifierProvider<PlanSyncController, PlanSyncState>(
  PlanSyncController.new,
);

class PlanSyncController extends Notifier<PlanSyncState> {
  PlanSyncStore get _store => ref.read(planSyncStoreProvider);
  CalendarSource get _source => ref.read(calendarSourceProvider);

  /// 動いている同期 (重ねて動かさない)。
  Future<int>? _running;

  @override
  PlanSyncState build() => _store.load();

  Future<void> _save(PlanSyncState next) async {
    state = next;
    await _store.save(next);
  }

  /// 端末のカレンダーを読む許可を求める。許可されたら true。
  Future<bool> ensureAccess() async =>
      await _source.hasAccess() || await _source.requestAccess();

  /// 選べるカレンダー (隠していないもの)。
  Future<List<DeviceCalendarInfo>> calendars() async => [
    for (final c in await _source.calendars())
      if (!c.hidden) c,
  ];

  /// 同期するカレンダーを変えて、すぐ写す。足した件数を返す。
  /// 外したカレンダーから写した予定は消さず、結び付けだけを外す (次の同期で外れる)。
  Future<int> setCalendars(Set<String> ids) async {
    await _save(state.copyWith(calendarIds: ids));
    if (ids.isEmpty) {
      // やめたら、写した予定はふつうの予定として残し、記録を消す
      await _save(const PlanSyncState());
      return 0;
    }
    return sync();
  }

  /// 元のカレンダーに合わせて、予定を足す・直す・消す。足した件数を返す。
  /// オフ・許可がない・ペアがない (解除したあとも) ときは何もしない。読めなかったら何もしない (消しすぎないように)。
  Future<int> sync() =>
      _running ??= _sync().whenComplete(() => _running = null);

  Future<int> _sync() async {
    if (!state.enabled) return 0;
    final data = ref.read(appControllerProvider).value;
    if (data?.pair == null || data!.pair!.isUnpaired) return 0;
    try {
      if (!await _source.hasAccess()) return 0;
      final present = {for (final c in await _source.calendars()) c.id};
      final selected = state.calendarIds.intersection(present);
      final today = dateOnly(ref.read(clockProvider)());
      final events = selected.isEmpty
          ? const <Never>[]
          : await _source.importEvents(
              today,
              DateTime(today.year, today.month, today.day + syncLookaheadDays),
              calendarIds: selected.toList(),
            );
      final result = planSync(
        events: events,
        selectedCalendars: selected,
        links: state.links,
        ignored: state.ignored,
        plans: data.plans,
        memories: data.memories,
        today: today,
      );
      final links = {...result.links};
      if (result.changesPlans) {
        final added = await ref
            .read(appControllerProvider.notifier)
            .applyPlanSync(
              adds: result.adds,
              updates: result.updates,
              deletes: result.deletes,
            );
        for (final (i, e) in result.adds.indexed) {
          links[e.id] = SyncLink(
            planId: added[i].id,
            calendarId: e.calendarId,
            fingerprint: syncFingerprint(e),
          );
        }
      }
      if (result.changesPlans ||
          !mapEquals(links, state.links) ||
          !setEquals(result.ignored, state.ignored)) {
        await _save(state.copyWith(links: links, ignored: result.ignored));
      }
      return result.adds.length;
    } on Exception catch (e) {
      debugPrint('plan sync failed: $e');
      return 0;
    }
  }
}
