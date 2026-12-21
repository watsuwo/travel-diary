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

  test('招待のメッセージをまるごと貼っても、中の合言葉を読む', () {
    final code = newInviteCode();
    final key = newPhotoKey();
    final token = formatInviteToken(code, key);
    final ja = parseInviteToken(
      '「お出かけ手帳」で、行きたい場所をいっしょに貯めて。招待コード (写真の鍵つき): $token',
    )!;
    expect(ja.code, code);
    expect(ja.key, key);
    // 英語のメッセージ (英字の言葉があっても混ぜない)・前後に改行
    final en = parseInviteToken('Join me on Odekake!\nInvite code: $token\n')!;
    expect((en.code, en.key), (code, key));
    // 招待コードだけのメッセージ
    final only = parseInviteToken('コード: ${formatInviteCode(code)} です')!;
    expect((only.code, only.key), (code, null));
    expect(parseInviteToken('よろしくね'), isNull);
  });

  test('いまの招待のメッセージ (サイトの URL と、改行のあとの合言葉) からも読む', () {
    final code = newInviteCode();
    final key = newPhotoKey();
    final token = formatInviteToken(code, key);
    for (final message in [
      '「お出かけ手帳」で、行きたい場所をいっしょに貯めよう。\n'
          'アプリの「手帳への参加」で、このメッセージをまるごと貼り付けてね。\n'
          'https://ode-kake.com/\n\n招待コード：\n$token',
      "Let's save places we want to go together in Odekake Techo.\n"
          'In the app, choose "Join with code" and paste this whole message.\n'
          'https://ode-kake.com/\n\nInvite code:\n$token',
      // 1 行の欄に貼ると、改行は消える
      'いっしょに貯めよう。https://ode-kake.com/招待コード：$token',
      'paste this whole message.https://ode-kake.com/Invite code:$token',
    ]) {
      final found = parseInviteToken(message)!;
      expect((found.code, found.key), (code, key));
    }
  });
}
