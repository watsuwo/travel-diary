import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:odekake_techo/domain/holidays.dart';

void main() {
  // 内閣府の祝日一覧 (2022〜2027) と、1 日ずつ突き合わせる
  final cao = <DateTime, String>{};
  for (final line in File(
    'test/fixtures/holidays_cao_2022_2027.csv',
  ).readAsLinesSync()) {
    if (line.startsWith('#') || line.startsWith('国民の祝日')) continue;
    final parts = line.split(',');
    final ymd = parts[0].split('/').map(int.parse).toList();
    cao[DateTime(ymd[0], ymd[1], ymd[2])] = parts[1];
  }

  const names = {
    Holiday.newYear: '元日',
    Holiday.comingOfAge: '成人の日',
    Holiday.foundation: '建国記念の日',
    Holiday.emperorBirthday: '天皇誕生日',
    Holiday.vernalEquinox: '春分の日',
    Holiday.showa: '昭和の日',
    Holiday.constitution: '憲法記念日',
    Holiday.greenery: 'みどりの日',
    Holiday.children: 'こどもの日',
    Holiday.marine: '海の日',
    Holiday.mountain: '山の日',
    Holiday.respectAged: '敬老の日',
    Holiday.autumnalEquinox: '秋分の日',
    Holiday.sports: 'スポーツの日',
    Holiday.culture: '文化の日',
    Holiday.laborThanksgiving: '勤労感謝の日',
    // 内閣府の一覧では、振替休日も国民の休日も「休日」と書く
    Holiday.substitute: '休日',
    Holiday.citizens: '休日',
  };

  test('2022〜2027 年は、内閣府の一覧と日付も名前も同じ', () {
    final mine = <DateTime, String>{};
    for (var year = 2022; year <= 2027; year++) {
      for (var m = 1; m <= 12; m++) {
        for (final e in holidaysInMonth(DateTime(year, m)).entries) {
          mine[e.key] = names[e.value]!;
        }
      }
    }
    expect(mine.length, cao.length);
    expect(
      {for (final e in mine.entries) e.key.toString(): e.value},
      {for (final e in cao.entries) e.key.toString(): e.value},
    );
  });

  test('振替休日と国民の休日', () {
    // 祝日が日曜なら、次の平日が振替休日
    expect(holidayOn(DateTime(2026, 5, 6)), Holiday.substitute); // 5/3(日)憲法記念日
    expect(holidayOn(DateTime(2027, 3, 22)), Holiday.substitute); // 3/21(日)春分の日
    expect(holidayOn(DateTime(2023, 1, 2)), Holiday.substitute); // 1/1(日)元日
    // 祝日にはさまれた平日は国民の休日
    expect(holidayOn(DateTime(2026, 9, 22)), Holiday.citizens); // 敬老の日と秋分の日のあいだ
    // 日曜は国民の休日にならない
    expect(holidayOn(DateTime(2026, 9, 20)), isNull);
  });

  test('ハッピーマンデーと春分・秋分の日', () {
    expect(holidayOn(DateTime(2026, 7, 20)), Holiday.marine);
    expect(holidayOn(DateTime(2026, 1, 12)), Holiday.comingOfAge);
    expect(holidayOn(DateTime(2026, 10, 12)), Holiday.sports);
    expect(holidayOn(DateTime(2030, 3, 20)), Holiday.vernalEquinox);
    expect(holidayOn(DateTime(2050, 9, 23)), Holiday.autumnalEquinox);
  });

  test('祝日でない日と、範囲の外 (2021 年以前・2100 年以降) は null', () {
    expect(holidayOn(DateTime(2026, 7, 21)), isNull);
    expect(holidayOn(DateTime(2021, 1, 1)), isNull);
    expect(holidayOn(DateTime(2100, 1, 1)), isNull);
    expect(holidaysInMonth(DateTime(2020, 5)), isEmpty);
  });

  test('時刻つきの日付でも、その日の祝日を返す', () {
    expect(holidayOn(DateTime(2026, 7, 20, 23, 59)), Holiday.marine);
  });
}
