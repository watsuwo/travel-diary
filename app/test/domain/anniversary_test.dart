import 'package:flutter_test/flutter_test.dart';
import 'package:odekake_techo/domain/anniversary.dart';

void main() {
  group('daysTogether', () {
    test('付き合った日が 1 日目', () {
      expect(daysTogether(DateTime(2024, 4, 1), DateTime(2024, 4, 1)), 1);
      expect(daysTogether(DateTime(2024, 4, 1), DateTime(2024, 4, 2)), 2);
    });

    test('付き合った日より前は 0', () {
      expect(daysTogether(DateTime(2024, 4, 1), DateTime(2024, 3, 31)), 0);
    });

    test('時刻は無視する', () {
      expect(
        daysTogether(DateTime(2024, 4, 1, 23, 59), DateTime(2024, 4, 2, 0, 1)),
        2,
      );
    });

    test('うるう年をまたぐ', () {
      expect(daysTogether(DateTime(2024, 2, 28), DateTime(2024, 3, 1)), 3);
    });
  });

  group('addMonthsClamped', () {
    test('月末の日は、その月の末日にそろえる', () {
      expect(addMonthsClamped(DateTime(2024, 1, 31), 1), DateTime(2024, 2, 29));
      expect(addMonthsClamped(DateTime(2023, 1, 31), 1), DateTime(2023, 2, 28));
      expect(addMonthsClamped(DateTime(2024, 1, 31), 3), DateTime(2024, 4, 30));
    });

    test('年をまたぐ', () {
      expect(
        addMonthsClamped(DateTime(2024, 11, 15), 3),
        DateTime(2025, 2, 15),
      );
    });
  });

  group('nextAnniversary', () {
    final start = DateTime(2024, 4, 1);

    test('次の月の記念日', () {
      final a = nextAnniversary(start, DateTime(2024, 4, 10));
      expect(a.date, DateTime(2024, 5, 1));
      expect((a.kind, a.count), (AnniversaryKind.monthly, 1));
    });

    test('記念日の当日はその日を返す', () {
      final a = nextAnniversary(start, DateTime(2024, 5, 1));
      expect(a.date, DateTime(2024, 5, 1));
    });

    test('12 か月目は周年', () {
      final a = nextAnniversary(start, DateTime(2025, 3, 15));
      expect(a.date, DateTime(2025, 4, 1));
      expect((a.kind, a.count), (AnniversaryKind.yearly, 1));
    });

    test('100 日目が月の記念日より先なら 100 日目', () {
      // 4/1 から 100 日目は 7/9。7/2 の時点では 7/1 (3か月) が過ぎ、次は 7/9 (100日目) か 8/1 (4か月)
      final a = nextAnniversary(start, DateTime(2024, 7, 2));
      expect(a.date, DateTime(2024, 7, 9));
      expect((a.kind, a.count), (AnniversaryKind.hundredDays, 100));
    });

    test('100 日目の翌日は、次の 200 日目か月の記念日', () {
      final a = nextAnniversary(start, DateTime(2024, 7, 10));
      expect(a.date, DateTime(2024, 8, 1));
    });

    test('月の記念日は 1 年目だけ。2 年目からは周年と日数の節目だけ', () {
      // 1 周年 (2025/4/1) の翌日。13か月記念日 (5/1) は出さず、次は 500 日目 (2025/8/13)
      final a = nextAnniversary(start, DateTime(2025, 4, 2));
      expect(a.date, DateTime(2025, 8, 13));
      expect((a.kind, a.count), (AnniversaryKind.hundredDays, 500));
      // 500 日目の翌日は、2 周年 (400・600 日目は出さない)
      final b = nextAnniversary(start, DateTime(2025, 8, 14));
      expect(b.date, DateTime(2026, 4, 1));
      expect((b.kind, b.count), (AnniversaryKind.yearly, 2));
      // 11 か月は出す
      final c = nextAnniversary(start, DateTime(2025, 2, 2));
      expect(c.date, DateTime(2025, 3, 1));
      expect((c.kind, c.count), (AnniversaryKind.monthly, 11));
    });

    test('1 年の記念日を数えると、1 年目は 11 か月・周年・100〜300 日目、2 年目からは年に 1〜2 回', () {
      List<Anniversary> inYear(int year) {
        final list = <Anniversary>[];
        var d = DateTime(year, 1, 1);
        while (d.year == year) {
          final a = nextAnniversary(start, d);
          if (a.date.year != year) break;
          list.add(a);
          d = DateTime(a.date.year, a.date.month, a.date.day + 1);
        }
        return list;
      }

      // 2024/4/1 から: 1〜8 か月 (5〜12 月) と 100・200 日目
      expect(inYear(2024), hasLength(10));
      // 2025: 9〜11 か月・1 周年・300・500 日目
      expect(inYear(2025), hasLength(6));
      // 2026: 2 周年と 1000 日目 (2026/12/26)
      expect(
        [for (final a in inYear(2026)) (a.kind, a.count)],
        [(AnniversaryKind.yearly, 2), (AnniversaryKind.hundredDays, 1000)],
      );
      expect(inYear(2027), [
        isA<Anniversary>().having((a) => a.count, 'count', 3),
      ]);
    });
  });

  group('nextDayMilestone', () {
    test('100・200・300・500・1000 日と、そのあと 1000 日ごと', () {
      expect(
        [
          for (final d in [0, 1, 100, 101, 301, 501, 1000, 1001, 2500])
            nextDayMilestone(d),
        ],
        [100, 100, 100, 200, 500, 1000, 1000, 2000, 3000],
      );
      expect(
        [
          for (final d in [100, 200, 300, 400, 500, 600, 1000, 1500, 3000])
            isDayMilestone(d),
        ],
        [true, true, true, false, true, false, true, false, true],
      );
    });
  });

  group('daysUntil', () {
    test('同じ日は 0、翌日は 1、過ぎたら負', () {
      final t = DateTime(2024, 5, 1, 18);
      expect(daysUntil(DateTime(2024, 5, 1), t), 0);
      expect(daysUntil(DateTime(2024, 5, 2), t), 1);
      expect(daysUntil(DateTime(2024, 4, 30), t), -1);
    });
  });
}
