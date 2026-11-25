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

/// 招待コード (6 文字)。
String newInviteCode() => List.generate(
  6,
  (_) => inviteCodeChars[_random.nextInt(inviteCodeChars.length)],
).join();
