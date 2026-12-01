// 付き合った日のほかの記念日 (誕生日など): 毎年の日の計算と、保存データの読み書き。
import 'package:flutter_test/flutter_test.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/domain/special_days.dart';

SpecialDay day(
  DateTime date, {
  bool yearly = true,
  SpecialDayKind kind = SpecialDayKind.other,
}) => SpecialDay(
  createdAt: DateTime(2024),
  updatedAt: DateTime(2024),
  id: 'd',
  kind: kind,
  title: 't',
  date: date,
  createdBy: 'me',
  yearly: yearly,
);

void main() {
  group('fallsOn', () {
    test('毎年の記念日は、月日が同じ日にあたる (記念日になった年より前は除く)', () {
      final d = day(DateTime(1999, 5, 4));
      expect(fallsOn(d, DateTime(2024, 5, 4)), isTrue);
      expect(fallsOn(d, DateTime(1999, 5, 4)), isTrue);
      expect(fallsOn(d, DateTime(1998, 5, 4)), isFalse);
      expect(fallsOn(d, DateTime(2024, 5, 5)), isFalse);
    });

    test('くり返さない記念日は、その日だけ', () {
      final d = day(DateTime(2024, 5, 4), yearly: false);
      expect(fallsOn(d, DateTime(2024, 5, 4, 15)), isTrue);
      expect(fallsOn(d, DateTime(2025, 5, 4)), isFalse);
    });

    test('2/29 生まれは、うるう年でない年は 2/28', () {
      final d = day(DateTime(2000, 2, 29));
      expect(fallsOn(d, DateTime(2024, 2, 29)), isTrue);
      expect(fallsOn(d, DateTime(2023, 2, 28)), isTrue);
      expect(fallsOn(d, DateTime(2023, 3, 1)), isFalse);
    });
  });

  test('yearsOn は年齢・周年を数える (くり返さないものは 0)', () {
    expect(yearsOn(day(DateTime(1999, 5, 4)), DateTime(2024, 5, 4)), 25);
    expect(
      yearsOn(day(DateTime(2024, 5, 4), yearly: false), DateTime(2024, 5, 4)),
      0,
    );
  });

  group('nextOccurrence', () {
    test('今日がその日なら今日、過ぎていれば来年', () {
      final d = day(DateTime(1999, 5, 4));
      expect(nextOccurrence(d, DateTime(2024, 5, 4, 9)), DateTime(2024, 5, 4));
      expect(nextOccurrence(d, DateTime(2024, 5, 5)), DateTime(2025, 5, 4));
      expect(nextOccurrence(d, DateTime(2024, 1, 1)), DateTime(2024, 5, 4));
    });

    test('これから来る記念日の日付 (まだ先の年) は、その日', () {
      expect(
        nextOccurrence(day(DateTime(2030, 5, 4)), DateTime(2024, 1, 1)),
        DateTime(2030, 5, 4),
      );
    });

    test('くり返さずに過ぎたものは null', () {
      final d = day(DateTime(2024, 5, 4), yearly: false);
      expect(nextOccurrence(d, DateTime(2024, 5, 5)), isNull);
      expect(nextOccurrence(d, DateTime(2024, 5, 4)), DateTime(2024, 5, 4));
    });

    test('2/29 生まれの次は、うるう年でなければ 2/28', () {
      final d = day(DateTime(2000, 2, 29));
      expect(nextOccurrence(d, DateTime(2024, 3, 1)), DateTime(2025, 2, 28));
    });
  });

  test('specialDaysInMonth はその月の記念日を日付ごとに返す', () {
    final a = day(DateTime(1999, 5, 4));
    final b = day(DateTime(2020, 5, 4), yearly: false);
    final c = day(DateTime(1990, 6, 1));
    final result = specialDaysInMonth([a, b, c], DateTime(2024, 5));
    expect(result.keys, [DateTime(2024, 5, 4)]);
    expect(result[DateTime(2024, 5, 4)], [a]);
  });

  test('nextSpecialDay はいちばん近いもの', () {
    final far = day(DateTime(1990, 12, 1));
    final near = day(DateTime(1990, 5, 10));
    final r = nextSpecialDay([far, near], DateTime(2024, 5, 1));
    expect(r!.day, near);
    expect(r.date, DateTime(2024, 5, 10));
    expect(nextSpecialDay(const [], DateTime(2024, 5, 1)), isNull);
  });

  group('保存データ', () {
    test('JSON に書いて読み直せる', () {
      final d = SpecialDay(
        createdAt: DateTime(2024),
        updatedAt: DateTime(2024),
        id: 'x',
        kind: SpecialDayKind.other,
        title: '初めて会った日',
        date: DateTime(2023, 12, 24),
        createdBy: 'me',
        yearly: false,
      );
      final back = SpecialDay.fromJson(d.toJson());
      expect(back.toJson(), d.toJson());
      expect(d.toJson()['date'], '2023-12-24');
    });

    test('誕生日は、保存データがくり返さないとなっていても毎年にする', () {
      final d = SpecialDay.fromJson({
        'id': 'x',
        'kind': 'birthday',
        'title': 'さき',
        'date': '1999-05-04',
        'createdAt': '2024-05-01T10:00:00.000',
        'updatedAt': '2024-05-01T10:00:00.000',
        'yearly': false,
      });
      expect(d.yearly, isTrue);
    });

    test('AppData に書いて読み直せる', () {
      final data = AppData(
        uid: 'me',
        specialDays: [day(DateTime(1999, 5, 4), kind: SpecialDayKind.birthday)],
      );
      expect(
        AppData.fromJson(data.toJson()).specialDays.single.toJson(),
        data.specialDays.single.toJson(),
      );
    });
  });
}
