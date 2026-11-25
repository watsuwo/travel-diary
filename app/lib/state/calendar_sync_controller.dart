// 端末カレンダーの読み取り (設定でオンにしたときだけ)。読んだ予定から「予定あり」の日を作り、
// 変わっていれば保存する (相手にも届き、空き日の提案に使われる)。送るのは日付だけ (docs/PRODUCT.md「カレンダーの作り方」)。
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/calendar_sync_store.dart';
import '../data/device_calendar_source.dart';
import '../domain/busy_days.dart';
import '../domain/models.dart';
import 'app_controller.dart';

/// 何日先まで読むか (予定の候補を探す日数 suggestDates の searchDays と合わせる)。
const busyLookaheadDays = 60;

final calendarSyncProvider =
    NotifierProvider<CalendarSyncController, CalendarSyncSettings>(
      CalendarSyncController.new,
    );

class CalendarSyncController extends Notifier<CalendarSyncSettings> {
  CalendarSyncStore get _store => ref.read(calendarSyncStoreProvider);
  CalendarSource get _source => ref.read(calendarSourceProvider);

  @override
  CalendarSyncSettings build() => _store.load();

  Future<void> _save(CalendarSyncSettings next) async {
    state = next;
    await _store.save(next);
  }

  /// 読み取りをオンにする。許可を求め、断られたら false (オンにしない)。
  Future<bool> enable() async {
    if (!await _source.hasAccess() && !await _source.requestAccess()) {
      return false;
    }
    await _save(state.copyWith(enabled: true));
    await sync();
    return true;
  }

  /// 読み取りをオフにし、保存した自分の「予定あり」の日を消す。
  Future<void> disable() async {
    await _save(state.copyWith(enabled: false));
    if (_canWrite(ref.read(appControllerProvider).value) != null) {
      await ref.read(appControllerProvider.notifier).setBusyDays(null);
    }
  }

  /// 端末のカレンダーの一覧と、いま読むものとして選んでいるもの。
  Future<({List<DeviceCalendarInfo> calendars, Set<String> selected})>
  calendars() async {
    final all = await _source.calendars();
    return (calendars: all, selected: _selectedIn(all));
  }

  /// 読むカレンダーを変えて、読み直す。
  Future<void> setCalendars(Set<String> ids) async {
    await _save(state.copyWith(calendarIds: ids));
    await sync();
  }

  /// 端末のカレンダーを読み直し、「予定あり」の日が変わっていれば保存する。
  /// オフ・許可がない・ペアがない (解除したあとも) ときは何もしない。読めなかったら何もしない (次に開いたときに読み直す)。
  Future<void> sync() async {
    if (!state.enabled) return;
    final data = _canWrite(ref.read(appControllerProvider).value);
    if (data == null) return;
    try {
      if (!await _source.hasAccess()) return;
      final all = await _source.calendars();
      final today = dateOnly(ref.read(clockProvider)());
      final to = DateTime(
        today.year,
        today.month,
        today.day + busyLookaheadDays,
      );
      final spans = await _source.spans(
        today,
        to,
        calendarIds: _selectedIn(all).toList(),
      );
      final days = busyDaysFrom(spans, from: today, to: to);
      final current = data.busy[data.uid];
      if (current != null && setEquals(current, days)) return;
      await ref.read(appControllerProvider.notifier).setBusyDays(days);
    } on Exception catch (e) {
      debugPrint('calendar sync failed: $e');
    }
  }

  /// 選んでいるカレンダーのうち、いま端末にあるもの。選んでいなければ、はじめに読むもの。
  Set<String> _selectedIn(List<DeviceCalendarInfo> all) {
    final chosen = state.calendarIds;
    return {
      for (final c in all)
        if (chosen == null ? c.selectedByDefault : chosen.contains(c.id)) c.id,
    };
  }

  /// 書けるデータ (ペアがあり、解除していない)。書けなければ null。
  static AppData? _canWrite(AppData? data) =>
      data?.pair == null || data!.pair!.isUnpaired ? null : data;
}
