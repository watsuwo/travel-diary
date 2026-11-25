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
