// 端末カレンダーの読み取りの設定の保存先。端末ごとの設定なので、ふたりで共有する AppData とは分けて持つ。
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 端末カレンダーの読み取りの設定。
class CalendarSyncSettings {
  const CalendarSyncSettings({this.enabled = false, this.calendarIds});

  /// 読み取りがオンか。保存していなければオフ。
  final bool enabled;

  /// 読むカレンダー。null なら、はじめに読むもの (自分で書き込める・隠していないカレンダー)。
  final Set<String>? calendarIds;

  CalendarSyncSettings copyWith({bool? enabled, Set<String>? calendarIds}) =>
      CalendarSyncSettings(
        enabled: enabled ?? this.enabled,
        calendarIds: calendarIds ?? this.calendarIds,
      );
}

abstract interface class CalendarSyncStore {
  CalendarSyncSettings load();

  Future<void> save(CalendarSyncSettings settings);
}

class LocalCalendarSyncStore implements CalendarSyncStore {
  LocalCalendarSyncStore(this._prefs);

  final SharedPreferences _prefs;

  /// 保存のキー。変えると設定が消える (pr-review 2.2)。
  static const enabledKey = 'settings.calendarSync.enabled.v1';
  static const calendarsKey = 'settings.calendarSync.calendars.v1';

  @override
  CalendarSyncSettings load() {
    final ids = _prefs.getStringList(calendarsKey);
    return CalendarSyncSettings(
      enabled: _prefs.getBool(enabledKey) ?? false,
      calendarIds: ids?.toSet(),
    );
  }

  @override
  Future<void> save(CalendarSyncSettings settings) async {
    await _prefs.setBool(enabledKey, settings.enabled);
    final ids = settings.calendarIds;
    if (ids == null) {
      await _prefs.remove(calendarsKey);
    } else {
      await _prefs.setStringList(calendarsKey, ids.toList()..sort());
    }
  }
}

/// テスト用。
class MemoryCalendarSyncStore implements CalendarSyncStore {
  MemoryCalendarSyncStore([this.settings = const CalendarSyncSettings()]);

  CalendarSyncSettings settings;

  @override
  CalendarSyncSettings load() => settings;

  @override
  Future<void> save(CalendarSyncSettings settings) async =>
      this.settings = settings;
}

/// 保存先。main で上書きする。
final calendarSyncStoreProvider = Provider<CalendarSyncStore>(
  (ref) => throw UnimplementedError('main で calendarSyncStoreProvider を上書きする'),
);
