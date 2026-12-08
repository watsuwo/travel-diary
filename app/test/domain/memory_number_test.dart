import 'package:flutter_test/flutter_test.dart';
import 'package:odekake_techo/domain/memory_views.dart';
import 'package:odekake_techo/domain/models.dart';

Memory memory(String id, DateTime date, DateTime createdAt) => Memory(
  id: id,
  title: id,
  date: date,
  createdBy: 'u',
  createdAt: createdAt,
  updatedAt: createdAt,
);

void main() {
  test('通し番号は作った順に数え、前の日の思い出をあとから足しても、ほかの番号は変わらない。消したら詰める', () {
    final a = memory('a', DateTime(2024, 5, 1), DateTime(2024, 5, 2));
    final b = memory('b', DateTime(2024, 6, 1), DateTime(2024, 6, 3));
    final all = [b, a];
    expect(memoryNumber(all, a), 1);
    expect(memoryNumber(all, b), 2);
    // 4 月に行った日の思い出を、あとから足す
    final old = memory('old', DateTime(2024, 4, 1), DateTime(2024, 7, 1));
    final more = [...all, old];
    expect(memoryNumber(more, a), 1);
    expect(memoryNumber(more, b), 2);
    expect(memoryNumber(more, old), 3);
    // 消したら詰める
    expect(memoryNumber([b, old], old), 2);
  });
}
