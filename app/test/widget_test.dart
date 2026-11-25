import 'package:flutter_test/flutter_test.dart';

import 'package:odekake_techo/main.dart';

void main() {
  testWidgets('下部タブで 4 つの画面を切り替えられる', (t) async {
    await t.pumpWidget(const OdekakeApp());
    expect(find.text('ホーム（準備中）'), findsOneWidget);

    for (final label in ['カレンダー', '行きたい', '思い出', 'ホーム']) {
      await t.tap(find.text(label).last);
      await t.pumpAndSettle();
      expect(find.text('$label（準備中）'), findsOneWidget);
    }
  });
}
