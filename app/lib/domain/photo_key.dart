// 写真の鍵と、招待の合言葉。
// 思い出の写真は、端末で暗号化してから Cloud Storage に上げる。鍵はペアの 2 人の端末にだけ置き、
// サーバー (運営) には渡さない。相手には、招待のメッセージに入れて渡す (サーバーを通らない)。
import 'dart:math';

import 'ids.dart';

final _random = Random.secure();

/// 写真の鍵の文字数。招待コードと同じ 31 種類の文字で 25 文字 (約 124 ビット)。
const photoKeyLength = 25;

/// 新しい写真の鍵。
String newPhotoKey() => List.generate(
  photoKeyLength,
  (_) => inviteCodeChars[_random.nextInt(inviteCodeChars.length)],
).join();

/// 写真の鍵の形か。
bool isPhotoKey(String key) =>
    RegExp('^[$inviteCodeChars]{$photoKeyLength}\$').hasMatch(key);

/// 入力された鍵を、保存している形にする (大文字にし、「-」と空白を除く)。
String normalizePhotoKey(String input) => normalizeInviteCode(input);

/// 画面に出す形。5 文字ずつ「-」で区切る (ABCDE-FGHJK-…)。
String formatPhotoKey(String key) => key.length == photoKeyLength
    ? [for (var i = 0; i < key.length; i += 5) key.substring(i, i + 5)]
          .join('-')
    : key;

/// 招待の合言葉 = 招待コード (サーバーが見る 10 文字) + 写真の鍵 (サーバーに渡さない 25 文字)。
/// 招待を受けた人は、この全部を貼り付ける。
String formatInviteToken(String code, String key) =>
    '${formatInviteCode(code)}-${formatPhotoKey(key)}';

/// 招待の合言葉を、招待コードと写真の鍵に分ける。招待コードだけ (10 文字) でもよく、そのときは鍵は null。
/// 招待のメッセージをまるごと貼っても、中の合言葉 (5 文字ずつ「-」で区切った形) を探して読む
/// (2026-12-16。前は合言葉だけを貼らないと読めなかった)。見つからなければ null。
({String code, String? key})? parseInviteToken(String input) {
  ({String code, String? key})? split(String text) {
    if (text.length == inviteCodeLength) return (code: text, key: null);
    if (text.length == inviteCodeLength + photoKeyLength) {
      return (
        code: text.substring(0, inviteCodeLength),
        key: text.substring(inviteCodeLength),
      );
    }
    return null;
  }

  if (split(normalizeInviteCode(input)) case final token?) return token;
  // メッセージの中の合言葉。鍵つき (7 区切り) を先に探し、なければ招待コードだけ (2 区切り)
  const c = '[$inviteCodeChars]';
  for (final groups in [7, 2]) {
    final found = RegExp(
      '(?<![A-Z0-9])$c{5}(?:[-ー－]$c{5}){${groups - 1}}(?![A-Z0-9])',
    ).firstMatch(input.toUpperCase());
    if (found != null) return split(normalizeInviteCode(found[0]!));
  }
  return null;
}
