// ID と招待コードを作る。
import 'dart:math';

final _random = Random.secure();

/// 重ならない ID (英数字 20 文字)。
String newId() {
  const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
  return List.generate(20, (_) => chars[_random.nextInt(chars.length)]).join();
}

/// 招待コードに使う文字。読み間違えやすい文字 (0/O、1/I/L) を使わない。
/// Cloud Functions の joinPair (firebase/functions/src/join.ts) の検証と合わせる。
const inviteCodeChars = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';

/// 招待コードの文字数。総当たりで当てられないよう 10 文字 (31 種類の 10 乗、約 8 京とおり)。
const inviteCodeLength = 10;

/// 招待コード (10 文字)。
String newInviteCode() => List.generate(
  inviteCodeLength,
  (_) => inviteCodeChars[_random.nextInt(inviteCodeChars.length)],
).join();

/// 画面と招待のメッセージに出す形。読みやすいよう 5 文字ずつ「-」で区切る (ABCDE-FGHJK)。
String formatInviteCode(String code) => code.length == inviteCodeLength
    ? '${code.substring(0, 5)}-${code.substring(5)}'
    : code;

/// 入力されたコードを、保存している形にする (大文字にし、「-」と空白を除く)。
String normalizeInviteCode(String input) =>
    input.toUpperCase().replaceAll(RegExp(r'[\s\-ー－]'), '');
