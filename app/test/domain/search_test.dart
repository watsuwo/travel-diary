import 'package:flutter_test/flutter_test.dart';
import 'package:odekake_techo/domain/search.dart';

void main() {
  test('全角と半角・ひらがなとカタカナ・大文字と小文字の違いを見ない', () {
    expect(normalizeForSearch('パン'), normalizeForSearch('ぱん'));
    expect(normalizeForSearch('ﾊﾟﾝ'), normalizeForSearch('パン'));
    expect(normalizeForSearch('ｶﾞｰﾃﾞﾝ'), normalizeForSearch('ガーデン'));
    expect(normalizeForSearch('ＣＡＦＥ'), 'cafe');
    expect(normalizeForSearch('Blue Bottle'), 'bluebottle');
    expect(normalizeForSearch('鎌倉　市'), '鎌倉市');
  });

  test('空白で区切ったことばが、どれも入っているものだけが合う。空なら全部合う', () {
    const fields = ['海辺のカフェ', '神奈川県', '鎌倉市'];
    expect(matchesSearch('', fields), isTrue);
    expect(matchesSearch('   ', fields), isTrue);
    expect(matchesSearch('かふぇ', fields), isTrue);
    expect(matchesSearch('鎌倉 カフェ', fields), isTrue);
    expect(matchesSearch('鎌倉　ｶﾌｪ', fields), isTrue);
    expect(matchesSearch('鎌倉 パン', fields), isFalse);
    // 項目をまたいでつながった文字には合わない
    expect(matchesSearch('カフェ神奈川', fields), isFalse);
  });
}
