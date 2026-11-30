import 'package:flutter_test/flutter_test.dart';
import 'package:odekake_techo/domain/ids.dart';

void main() {
  test('招待コードは 10 文字で、読み間違えやすい文字を含まない。5 文字ずつ区切って見せ、入力は区切りと空白を除いて読む', () {
    final code = newInviteCode();
    expect(code, matches(RegExp(r'^[A-HJKMNP-Z2-9]{10}$')));
    expect(formatInviteCode('ABCDE23456'), 'ABCDE-23456');
    expect(normalizeInviteCode(' abcde-23456 '), 'ABCDE23456');
    expect(normalizeInviteCode('ABCDE 23456'), 'ABCDE23456');
  });
}
