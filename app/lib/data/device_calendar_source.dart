// 端末のカレンダーを読む (読むだけ。書かない)。読むのは、設定で本人がオンにしたときと、予定の取り込みを開いたときだけ。
// 空き日の提案 ([CalendarSource.spans]) には、予定の中身 (題名・場所など) を渡さず、日付を決めるのに要る開始・終了・終日・空き時間だけを渡す。
// 予定の取り込み ([CalendarSource.importEvents]) は、本人が選ぶ画面に出すために題名・場所・日時を渡す (選んだものだけを予定にする)。
import 'package:device_calendar_plus/device_calendar_plus.dart' as dc;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/busy_days.dart';
import '../domain/plan_import.dart';

/// 端末のカレンダー 1 つ。
class const DeviceCalendarInfo({
  required final String id,
  required final String name,

  /// 書き込めないカレンダー (祝日・誕生日・照会しているカレンダーなど)。はじめは読まない。
  final bool readOnly = false,
  final bool hidden = false,
  final String? colorHex,
}) {
  /// はじめに読むカレンダーか (自分で書き込める・隠していないもの)。
  bool get selectedByDefault => !readOnly && !hidden;
}

abstract interface class CalendarSource {
  /// 読む許可があるか。
  Future<bool> hasAccess();

  /// 読む許可を求める。許可されたら true。
  Future<bool> requestAccess();

  /// 端末の設定のアプリの画面を開く (一度断った許可を出し直してもらうため)。
  Future<void> openSettings();

  Future<List<DeviceCalendarInfo>> calendars();

  /// [from] から [to] までの予定。[calendarIds] のカレンダーだけ。
  Future<List<CalendarSpan>> spans(
    DateTime from,
    DateTime to, {
    required List<String> calendarIds,
  });

  /// 予定の取り込みに出す、[from] から [to] までの予定 (名前・場所・日時)。[calendarIds] のカレンダーだけ。
  Future<List<ExternalEvent>> importEvents(
    DateTime from,
    DateTime to, {
    required List<String> calendarIds,
  });
}

/// device_calendar_plus で端末のカレンダーを読む。
class DeviceCalendarSource implements CalendarSource {
  dc.DeviceCalendar get _plugin => dc.DeviceCalendar.instance;

  @override
  Future<bool> hasAccess() async =>
      await _plugin.hasPermissions() == dc.CalendarPermissionStatus.granted;

  @override
  Future<bool> requestAccess() async =>
      await _plugin.requestPermissions() == dc.CalendarPermissionStatus.granted;

  @override
  Future<void> openSettings() => _plugin.openAppSettings();

  @override
  Future<List<DeviceCalendarInfo>> calendars() async => [
    for (final c in await _plugin.listCalendars())
      DeviceCalendarInfo(
        id: c.id,
        name: c.name,
        readOnly: c.readOnly,
        hidden: c.hidden,
        colorHex: c.colorHex,
      ),
  ];

  @override
  Future<List<CalendarSpan>> spans(
    DateTime from,
    DateTime to, {
    required List<String> calendarIds,
  }) async {
    if (calendarIds.isEmpty) return const [];
    final events = await _plugin.listEvents(from, to, calendarIds: calendarIds);
    return [
      for (final e in events)
        if (e.status != dc.EventStatus.canceled)
          CalendarSpan(
            // 終日の予定の日付はタイムゾーンによらない (UTC の 0 時のことがある) ので、
            // 年月日をそのまま端末の日付にする
            start: e.isAllDay ? _floating(e.startDate) : e.startDate,
            end: e.isAllDay ? _floating(e.endDate) : e.endDate,
            allDay: e.isAllDay,
            free: e.availability == dc.EventAvailability.free,
          ),
    ];
  }

  @override
  Future<List<ExternalEvent>> importEvents(
    DateTime from,
    DateTime to, {
    required List<String> calendarIds,
  }) async {
    if (calendarIds.isEmpty) return const [];
    final events = await _plugin.listEvents(from, to, calendarIds: calendarIds);
    return [
      for (final e in events)
        if (e.status != dc.EventStatus.canceled)
          ExternalEvent.fromRange(
            id: e.instanceId,
            title: e.title,
            start: e.isAllDay ? _floating(e.startDate) : e.startDate,
            end: e.isAllDay ? _floating(e.endDate) : e.endDate,
            allDay: e.isAllDay,
            location: e.location ?? '',
            calendarId: e.calendarId,
          ),
    ];
  }
}

DateTime _floating(DateTime d) => DateTime(d.year, d.month, d.day);

/// 端末のカレンダー。テストでは差し替える。
final calendarSourceProvider = Provider<CalendarSource>(
  (ref) => DeviceCalendarSource(),
);
