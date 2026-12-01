import 'package:flutter_test/flutter_test.dart';
import 'package:odekake_techo/ui/confirm.dart';

void main() {
  test('確認の文を、問い (見出し) と説明に分ける。問いがなければ全部を説明にする', () {
    expect(splitQuestion('「海辺のカフェ」を行きたい場所から削除しますか？相手の一覧からも消えます。'), (
      '「海辺のカフェ」を行きたい場所から削除しますか？',
      '相手の一覧からも消えます。',
    ));
    expect(splitQuestion('Delete "Cafe"? It will be removed.'), (
      'Delete "Cafe"?',
      'It will be removed.',
    ));
    expect(splitQuestion('予定を削除しますか？'), ('予定を削除しますか？', null));
    expect(splitQuestion('削除します。'), (null, '削除します。'));
  });
}
