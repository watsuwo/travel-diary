import 'package:flutter_test/flutter_test.dart';
import 'package:odekake_techo/domain/ids.dart';
import 'package:odekake_techo/domain/photo_key.dart';

void main() {
  test('写真の鍵は 25 文字で、毎回ちがう', () {
    final a = newPhotoKey();
    expect(a.length, photoKeyLength);
    expect(isPhotoKey(a), isTrue);
    expect(newPhotoKey(), isNot(a));
  });

  test('招待の合言葉は、招待コードと鍵に分けられる (区切り・小文字・空白は無視)', () {
    final code = newInviteCode();
    final key = newPhotoKey();
    final token = formatInviteToken(code, key);
    expect(token.split('-').length, 2 + 5);
    final parsed = parseInviteToken('  ${token.toLowerCase()} ')!;
    expect(parsed.code, code);
    expect(parsed.key, key);
  });

  test('招待コードだけでもよい (鍵は null)。長さが合わなければ null', () {
    final code = newInviteCode();
    expect(parseInviteToken(formatInviteCode(code))!.key, isNull);
    expect(parseInviteToken(formatInviteCode(code))!.code, code);
    expect(parseInviteToken('ABC'), isNull);
    expect(parseInviteToken('${code}X'), isNull);
  });
}
