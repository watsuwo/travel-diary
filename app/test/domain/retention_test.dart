import 'package:flutter_test/flutter_test.dart';
import 'package:odekake_techo/domain/retention.dart';

void main() {
  final at = DateTime.utc(2026, 1, 1, 9);

  test('解除からちょうど 30 日で消してよくなる。その 1 ミリ秒前は消さない', () {
    expect(deletableAt(at), DateTime.utc(2026, 1, 31, 9));
    expect(isDeletable(at, DateTime.utc(2026, 1, 31, 8, 59, 59, 999)), isFalse);
    expect(isDeletable(at, DateTime.utc(2026, 1, 31, 9)), isTrue);
  });

  test('残り日数は切り上げ。解除した日は 30 日、消してよければ 0', () {
    expect(daysUntilDeletion(at, at), 30);
    expect(daysUntilDeletion(at, at.add(const Duration(hours: 1))), 30);
    expect(daysUntilDeletion(at, at.add(const Duration(days: 1))), 29);
    expect(daysUntilDeletion(at, DateTime.utc(2026, 1, 31, 8)), 1);
    expect(daysUntilDeletion(at, DateTime.utc(2026, 1, 31, 9)), 0);
    expect(daysUntilDeletion(at, DateTime.utc(2026, 3, 1)), 0);
  });
}
