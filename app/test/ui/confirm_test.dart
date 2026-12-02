import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/l10n/app_localizations.dart';
import 'package:odekake_techo/ui/confirm.dart';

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
    expect(find.text('「次はどこ？」の予定を削除しますか？'), findsOneWidget);
    expect(find.text('相手のカレンダーからも消えます。'), findsOneWidget);
  });
}
