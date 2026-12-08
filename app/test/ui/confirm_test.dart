import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/l10n/app_localizations.dart';
import 'package:odekake_techo/ui/confirm.dart';

import '../support/finders.dart';

void main() {
  testWidgets('削除の確認は、問い (見出し) と説明を別々に出す。題に「？」があっても見出しは割れない', (t) async {
    await t.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => confirmDelete(
              context,
              title: '「次はどこ？」の予定を削除しますか？',
              body: '相手のカレンダーからも消えます。',
            ),
            child: const Text('開く'),
          ),
        ),
      ),
    );
    await t.tap(find.text('開く'));
    await t.pumpAndSettle();
    expect(findDialogTitle('「次はどこ？」の予定を削除しますか？'), findsOneWidget);
    expect(find.text('相手のカレンダーからも消えます。'), findsOneWidget);
  });

  test('見出しの終わりの言葉は、語結合子でつないで折らない', () {
    expect(
      keepLastPhrase('「鎌倉の大仏」の予定を削除しますか？'),
      '「鎌倉の大仏」の予定を${'削除しますか？'.split('').join('\u2060')}',
    );
    expect(
      keepLastPhrase('「海辺のカフェ」を行きたい場所から削除しますか？'),
      '「海辺のカフェ」を行きたい場所から${'削除しますか？'.split('').join('\u2060')}',
    );
    // 区切りのない見出しは、そのまま
    expect(keepLastPhrase('同じ場所の保存'), '同じ場所の保存');
    expect(keepLastPhrase('書きかけの内容を破棄しますか？'), contains('\u2060'));
    expect(
      keepLastPhrase('アカウントを削除しますか？').replaceAll('\u2060', ''),
      'アカウントを削除しますか？',
    );
  });
}
