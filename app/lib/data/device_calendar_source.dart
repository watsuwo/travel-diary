// 端末のカレンダーを読む (読むだけ。書かない)。読むのは、予定の取り込みを開いたときと、設定で予定の同期を選んだときだけ。
// [CalendarSource.importEvents] は題名・場所・日時を渡す。取り込みでは本人が選んだものだけを、同期では選んだカレンダーの予定を予定にする。
import 'package:device_calendar_plus/device_calendar_plus.dart' as dc;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/plan_import.dart';

/// 端末のカレンダー 1 つ。
class const DeviceCalendarInfo({
  required final String id,
  required final String name,

  /// 書き込めないカレンダー (祝日・誕生日・照会しているカレンダーなど)。取り込みでは、はじめは選ばない。
  final bool readOnly = false,
  final bool hidden = false,
  final String? colorHex,
}) {
  /// 取り込みで、はじめに選んでおくカレンダーか (自分で書き込める・隠していないもの)。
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

  /// 予定の取り込み・同期に使う、[from] から [to] までの予定 (名前・場所・日時)。[calendarIds] のカレンダーだけ。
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
            // 終日の予定の日付はタイムゾーンによらない (UTC の 0 時のことがある) ので、
            // 年月日をそのまま端末の日付にする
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
