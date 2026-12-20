import 'package:flutter_test/flutter_test.dart';
import 'package:odekake_techo/domain/day_keys.dart';
import 'package:odekake_techo/domain/models.dart';

void main() {
  test('日付は "2024-05-04" の形で保存し、形の違うものは読まない', () {
    expect(ymd(DateTime(2024, 5, 4)), '2024-05-04');
    expect(parseDayKey('2024-05-04'), DateTime(2024, 5, 4));
    for (final v in ['2024-5-4', '2024-02-30', '20240504', null, 20240504]) {
      expect(parseDayKey(v), isNull, reason: '$v');
    }
  });

  test('日付の並びは、形の違うものを飛ばして読む', () {
    expect(dayKeysFromJson(['2024-05-04', 'x', 3, '2024-05-05']), {
      DateTime(2024, 5, 4),
      DateTime(2024, 5, 5),
    });
    expect(dayKeysFromJson(null), isEmpty);
  });
}
