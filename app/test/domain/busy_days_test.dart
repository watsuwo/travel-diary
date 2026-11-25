import 'package:flutter_test/flutter_test.dart';
import 'package:odekake_techo/domain/busy_days.dart';
import 'package:odekake_techo/domain/models.dart';

void main() {
  final from = DateTime(2024, 5, 1);
  final to = DateTime(2024, 6, 1);
  Set<DateTime> days(List<CalendarSpan> spans) =>
      busyDaysFrom(spans, from: from, to: to);

  test('時間の決まった予定は、その日を予定ありにする。日をまたげば両方の日', () {
    expect(
      days([
        CalendarSpan(
          start: DateTime(2024, 5, 4, 10),
          end: DateTime(2024, 5, 4, 11),
        ),
        CalendarSpan(
          start: DateTime(2024, 5, 10, 22),
          end: DateTime(2024, 5, 11, 2),
        ),
      ]),
      {DateTime(2024, 5, 4), DateTime(2024, 5, 10), DateTime(2024, 5, 11)},
    );
  });

  test('0 時ちょうどに終わる予定・終日の予定は、終わりの日を含まない', () {
    expect(
      days([
        CalendarSpan(
          start: DateTime(2024, 5, 4, 20),
          end: DateTime(2024, 5, 5),
        ),
        CalendarSpan(
          start: DateTime(2024, 5, 18),
          end: DateTime(2024, 5, 20),
          allDay: true,
        ),
      ]),
      {DateTime(2024, 5, 4), DateTime(2024, 5, 18), DateTime(2024, 5, 19)},
    );
  });

  test('空き時間の予定・長すぎる予定・長さのない予定は入れない', () {
    expect(
      days([
        CalendarSpan(
          start: DateTime(2024, 5, 4, 10),
          end: DateTime(2024, 5, 4, 11),
          free: true,
        ),
        CalendarSpan(
          start: DateTime(2024, 5, 1),
          end: DateTime(2024, 5, 16),
          allDay: true,
        ),
        CalendarSpan(
          start: DateTime(2024, 5, 8, 9),
          end: DateTime(2024, 5, 8, 9),
        ),
      ]),
      isEmpty,
    );
    // 14 日ちょうどの予定は入れる
    expect(
      days([
        CalendarSpan(
          start: DateTime(2024, 5, 1),
          end: DateTime(2024, 5, 15),
          allDay: true,
        ),
      ]).length,
      14,
    );
  });

  test('読む期間の外の日は入れない', () {
    expect(
      days([
        CalendarSpan(
          start: DateTime(2024, 4, 30, 23),
          end: DateTime(2024, 5, 1, 1),
        ),
        CalendarSpan(
          start: DateTime(2024, 5, 31, 23),
          end: DateTime(2024, 6, 1, 1),
        ),
      ]),
      {DateTime(2024, 5, 1), DateTime(2024, 5, 31)},
    );
  });

  test('日付は "2024-05-04" の形で保存し、形の違うものは読まない', () {
    expect(ymd(DateTime(2024, 5, 4)), '2024-05-04');
    expect(parseDayKey('2024-05-04'), DateTime(2024, 5, 4));
    for (final v in ['2024-5-4', '2024-02-30', '20240504', null, 20240504]) {
      expect(parseDayKey(v), isNull, reason: '$v');
    }
  });
}
