// 日本語 (app_ja.arb) と英語 (app_en.arb) の文言がそろっているか (pr-review 2.4)。
// 片方にしかないキーや、プレースホルダーの食い違いがあると、その言語で文が欠けたり崩れたりする。
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> readArb(String name) =>
    jsonDecode(File('lib/l10n/$name').readAsStringSync())
        as Map<String, Object?>;

/// 文言のキー (@ で始まるメタデータを除く)。
Set<String> messageKeys(Map<String, Object?> arb) =>
    arb.keys.where((k) => !k.startsWith('@')).toSet();

/// 文の中のプレースホルダーの名前 ({date}・{count, plural, ...} の date・count)。
Set<String> placeholdersIn(String message) =>
    RegExp(r'\{(\w+)\s*[,}]')
        .allMatches(message)
        .map((m) => m.group(1)!)
        .toSet();

void main() {
  final ja = readArb('app_ja.arb');
  final en = readArb('app_en.arb');

  test('ロケールの指定', () {
    expect(ja['@@locale'], 'ja');
    expect(en['@@locale'], 'en');
  });

  test('日本語と英語に同じキーがある', () {
    final jaKeys = messageKeys(ja);
    final enKeys = messageKeys(en);
    expect(jaKeys.difference(enKeys), isEmpty, reason: '英語にないキー');
    expect(enKeys.difference(jaKeys), isEmpty, reason: '日本語にないキー');
  });

  test('日本語 (もと) のキーには、訳す人のための説明がある', () {
    for (final key in messageKeys(ja)) {
      final meta = ja['@$key'] as Map<String, Object?>?;
      expect(meta?['description'], isA<String>(), reason: key);
    }
  });

  test('プレースホルダーが日本語・英語・メタデータで食い違わない', () {
    for (final key in messageKeys(ja)) {
      final declared =
          ((ja['@$key'] as Map<String, Object?>?)?['placeholders']
                  as Map<String, Object?>?)
              ?.keys
              .toSet() ??
          <String>{};
      expect(placeholdersIn(ja[key]! as String), declared, reason: 'ja $key');
      expect(placeholdersIn(en[key]! as String), declared, reason: 'en $key');
    }
  });
}
