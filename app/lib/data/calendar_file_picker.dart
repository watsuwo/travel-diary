// 予定の取り込みで、.ics (iCalendar) のファイルを選んで読む。ライフベア・Google カレンダーなどから書き出したもの。
// 読んだ中身は選ぶ画面に出すだけで、ファイルも中身も保存しない。
import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 読むファイルの大きさの上限 (これより大きいファイルは読まない。数年分の予定でも数 MB に収まる)。
const maxCalendarFileBytes = 10 * 1024 * 1024;

/// 大きすぎるファイル。
class CalendarFileTooLarge implements Exception {
  const CalendarFileTooLarge();
}

abstract interface class CalendarFilePicker {
  /// ファイルを選んでもらい、中身の文を返す。選ばなかったら null。
  /// 大きすぎれば [CalendarFileTooLarge]。
  Future<String?> pick();
}

class SystemCalendarFilePicker implements CalendarFilePicker {
  static const _types = [
    XTypeGroup(
      label: 'iCalendar',
      extensions: ['ics', 'ical', 'ifb', 'icalendar'],
      mimeTypes: ['text/calendar'],
      uniformTypeIdentifiers: ['com.apple.ical.ics', 'public.calendar-event'],
    ),
  ];

  @override
  Future<String?> pick() async {
    final file = await openFile(acceptedTypeGroups: _types);
    if (file == null) return null;
    if (await file.length() > maxCalendarFileBytes) {
      throw const CalendarFileTooLarge();
    }
    return utf8.decode(await file.readAsBytes(), allowMalformed: true);
  }
}

/// ファイルを選ぶ部品。テストでは差し替える。
final calendarFilePickerProvider = Provider<CalendarFilePicker>(
  (ref) => SystemCalendarFilePicker(),
);
