// 予定の取り込み: .ics の読み方と、選ぶ画面に出す予定の決め方 (docs/DESIGN.md「07 予定の取り込み」)。
import 'package:flutter_test/flutter_test.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/domain/plan_import.dart';

String ics(String events) =>
    'BEGIN:VCALENDAR\r\nVERSION:2.0\r\nPRODID:-//test//EN\r\n${events}END:VCALENDAR\r\n';

Plan plan(String title, DateTime date) => Plan(
  id: title,
  title: title,
  date: date,
  createdBy: 'me',
  createdAt: date,
  updatedAt: date,
);

ExternalEvent event(
  String id,
  DateTime date, {
  String? title,
  DateTime? lastDay,
  String? startTime,
}) => ExternalEvent(
  id: id,
  title: title ?? id,
  date: date,
  lastDay: lastDay ?? date,
  startTime: startTime,
);

void main() {
  group('parseIcs', () {
    test('時刻の予定は開始時刻を読み、終日の予定は終わりの前の日までにする', () {
      final events = parseIcs(
        ics(
          'BEGIN:VEVENT\r\nUID:a\r\nSUMMARY:水族館\r\nLOCATION:江の島\r\n'
          'DTSTART:20240504T130000\r\nDTEND:20240504T170000\r\nEND:VEVENT\r\n'
          'BEGIN:VEVENT\r\nUID:b\r\nSUMMARY:旅行\r\n'
          'DTSTART;VALUE=DATE:20240503\r\nDTEND;VALUE=DATE:20240506\r\nEND:VEVENT\r\n',
        ),
      );
      expect(events, hasLength(2));
      final [a, b] = events;
      expect(a.title, '水族館');
      expect(a.location, '江の島');
      expect(a.date, DateTime(2024, 5, 4));
      expect(a.lastDay, DateTime(2024, 5, 4));
      expect(a.startTime, '13:00');
      expect(b.date, DateTime(2024, 5, 3));
      expect(b.lastDay, DateTime(2024, 5, 5));
      expect(b.startTime, isNull);
      expect(b.dayCount, 3);
    });

    test('UTC の時刻は端末の時刻に直す', () {
      final [e] = parseIcs(
        ics(
          'BEGIN:VEVENT\r\nSUMMARY:映画\r\nDTSTART:20240504T030000Z\r\n'
          'DURATION:PT2H\r\nEND:VEVENT\r\n',
        ),
      );
      final local = DateTime.utc(2024, 5, 4, 3).toLocal();
      expect(e.date, dateOnly(local));
      expect(
        e.startTime,
        '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}',
      );
    });

    test('折り返した行をつなぎ、エスケープを戻し、名前と場所は 1 行にする', () {
      final [e] = parseIcs(
        ics(
          'BEGIN:VEVENT\r\nSUMMARY;LANGUAGE=ja:鎌倉\\, 江の島\r\n  めぐり\r\n'
          'LOCATION:神奈川県\\n鎌倉市\r\nDTSTART;TZID=Asia/Tokyo:20240504T100000\r\n'
          'END:VEVENT\r\n',
        ),
      );
      expect(e.title, '鎌倉, 江の島 めぐり');
      expect(e.location, '神奈川県 鎌倉市');
      expect(e.startTime, '10:00');
    });

    test('取り消した予定と、日付のない予定は読まない。予定の中の通知 (VALARM) は飛ばす', () {
      final events = parseIcs(
        ics(
          'BEGIN:VEVENT\r\nSUMMARY:中止\r\nSTATUS:CANCELLED\r\nDTSTART;VALUE=DATE:20240504\r\nEND:VEVENT\r\n'
          'BEGIN:VEVENT\r\nSUMMARY:日付なし\r\nEND:VEVENT\r\n'
          'BEGIN:VEVENT\r\nSUMMARY:カフェ\r\nDTSTART;VALUE=DATE:20240505\r\n'
          'BEGIN:VALARM\r\nSUMMARY:通知\r\nTRIGGER:-PT1H\r\nEND:VALARM\r\nEND:VEVENT\r\n',
        ),
      );
      expect(events.map((e) => e.title), ['カフェ']);
    });

    test('iCalendar でなければ FormatException', () {
      expect(
        () => parseIcs('title,date\n水族館,2024-05-04'),
        throwsFormatException,
      );
    });

    test('長い名前は予定の名前の上限で切る', () {
      final [e] = parseIcs(
        ics(
          'BEGIN:VEVENT\r\nSUMMARY:${'あ' * 250}\r\nDTSTART;VALUE=DATE:20240504\r\nEND:VEVENT\r\n',
        ),
      );
      expect(e.title.length, maxPlanTitleLength);
    });
  });

  group('ExternalEvent.fromRange', () {
    test('0 時ちょうどに終わる予定は、その日を含まない', () {
      final e = ExternalEvent.fromRange(
        id: 'x',
        title: '夜',
        start: DateTime(2024, 5, 4, 20),
        end: DateTime(2024, 5, 5),
        allDay: false,
      );
      expect(e.lastDay, DateTime(2024, 5, 4));
      expect(e.startTime, '20:00');
    });
  });

  group('importCandidates', () {
    final today = DateTime(2024, 5, 1);

    test('日付と開始時刻の順 (時刻のない予定はその日の最後)。過ぎた予定は from より前なら出さない', () {
      final shown = importCandidates(
        [
          event('昼', DateTime(2024, 5, 4), startTime: '12:00'),
          event('終日', DateTime(2024, 5, 4)),
          event('朝', DateTime(2024, 5, 4), startTime: '09:00'),
          event('先月', DateTime(2024, 4, 20)),
          event('昨日から', DateTime(2024, 4, 30), lastDay: DateTime(2024, 5, 2)),
        ],
        existing: const [],
        from: today,
      );
      expect(shown.map((c) => c.event.title), ['昨日から', '朝', '昼', '終日']);
      expect(
        importCandidates([
          event('先月', DateTime(2024, 4, 20)),
        ], existing: const []),
        hasLength(1),
      );
    });

    test('同じ名前・同じ初日の予定は追加済み。15 日以上は選べない。名前のない予定は出さず、重なりは 1 つにする', () {
      final shown = importCandidates(
        [
          event('水族館', DateTime(2024, 5, 4)),
          event('長期', DateTime(2024, 5, 5), lastDay: DateTime(2024, 5, 19)),
          event('2週間', DateTime(2024, 5, 6), lastDay: DateTime(2024, 5, 19)),
          event('x', DateTime(2024, 5, 7), title: '  '),
          event('a', DateTime(2024, 5, 8), title: '映画'),
          event('b', DateTime(2024, 5, 8), title: '映画'),
        ],
        existing: [plan('水族館', DateTime(2024, 5, 4))],
        from: today,
      );
      expect(
        [for (final c in shown) (c.event.id, c.block)],
        [
          ('水族館', ImportBlock.added),
          ('長期', ImportBlock.tooLong),
          ('2週間', null),
          ('a', null),
        ],
      );
    });
  });
}
