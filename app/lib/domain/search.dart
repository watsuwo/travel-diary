// 行きたい場所と思い出の検索で、入れた文字と名前を比べる (docs/DESIGN.md「04 行きたい: 探す・絞り込む・並べ替える」)。

/// 比べる前にそろえた文字。全角の英数字・記号は半角に、カタカナはひらがなに、英字は小文字にし、
/// 空白 (全角も) を除く。「ﾊﾟﾝ」「パン」「ぱん」、「ＣＡＦＥ」「cafe」を同じに見る。
String normalizeForSearch(String s) {
  final out = StringBuffer();
  for (final rune in s.runes) {
    var c = rune;
    // 全角の英数字・記号 (！〜～) は半角に
    if (c >= 0xFF01 && c <= 0xFF5E) c -= 0xFEE0;
    // 空白は除く
    if (c == 0x20 || c == 0x3000 || c == 0x09 || c == 0x0A) continue;
    // カタカナ (ァ〜ヶ) はひらがなに
    if (c >= 0x30A1 && c <= 0x30F6) c -= 0x60;
    out.writeCharCode(c);
  }
  return _halfwidthKana(out.toString()).toLowerCase();
}

/// [query] のことばが、[fields] のどれかにすべて入っているか。[query] は空白で区切って、どれも含むものだけを残す
/// (「鎌倉 カフェ」は、鎌倉とカフェの両方を含むもの)。ことばは名前・地域などのどこに入っていてもよい。
/// [query] が空なら true。
bool matchesSearch(String query, Iterable<String> fields) {
  final words = [
    for (final w in query.split(RegExp(r'[\s　]+')))
      if (w.isNotEmpty) normalizeForSearch(w),
  ];
  if (words.isEmpty) return true;
  final haystack = fields.map(normalizeForSearch).join('\u0000');
  return words.every(haystack.contains);
}

/// 半角カタカナ (ｱ・ﾊﾟ など) を、ひらがなにする。濁点・半濁点は前の文字に付ける。
String _halfwidthKana(String s) {
  if (!s.runes.any((c) => c >= 0xFF61 && c <= 0xFF9F)) return s;
  final out = StringBuffer();
  final runes = s.runes.toList();
  for (var i = 0; i < runes.length; i++) {
    final c = runes[i];
    final base = _halfKana[c];
    if (base == null) {
      out.writeCharCode(c);
      continue;
    }
    var k = base;
    final next = i + 1 < runes.length ? runes[i + 1] : null;
    if (next == 0xFF9E && _dakuten.containsKey(k)) {
      k = _dakuten[k]!;
      i++;
    } else if (next == 0xFF9F && _handakuten.containsKey(k)) {
      k = _handakuten[k]!;
      i++;
    }
    out.write(k);
  }
  return out.toString();
}

const _halfKanaChars =
    'をぁぃぅぇぉゃゅょっーあいうえおかきくけこさしすせそたちつてとなにぬねのはひふへほまみむめもやゆよらりるれろわん';

/// 半角カタカナ (U+FF66〜U+FF9D) → ひらがな。
final Map<int, String> _halfKana = {
  for (var i = 0; i < _halfKanaChars.length; i++) 0xFF66 + i: _halfKanaChars[i],
};

const _dakuten = {
  'か': 'が', 'き': 'ぎ', 'く': 'ぐ', 'け': 'げ', 'こ': 'ご', //
  'さ': 'ざ', 'し': 'じ', 'す': 'ず', 'せ': 'ぜ', 'そ': 'ぞ',
  'た': 'だ', 'ち': 'ぢ', 'つ': 'づ', 'て': 'で', 'と': 'ど',
  'は': 'ば', 'ひ': 'び', 'ふ': 'ぶ', 'へ': 'べ', 'ほ': 'ぼ',
  'う': 'ゔ',
};

const _handakuten = {'は': 'ぱ', 'ひ': 'ぴ', 'ふ': 'ぷ', 'へ': 'ぺ', 'ほ': 'ぽ'};
