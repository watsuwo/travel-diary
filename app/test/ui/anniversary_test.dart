// 設定から、好きな名前の記念日を足し・直し・消せる。毎年カレンダーに出る (docs/DESIGN.md「設定: 並びと見た目」)。
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/domain/models.dart';

import '../support/fakes.dart';
import 'calendar_sync_test.dart' show openSettings, tapTile;
import '../support/finders.dart';

void main() {
  testWidgets('名前と日付を入れて記念日を足し、名前を直して、消せる', (t) async {
    final repo = MemoryAppRepository(seededData(withPartner: true));
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    await openSettings(t);

    await tapTile(t, 'settings.addAnniversary');
    // 名前と日付がそろうまで保存できない
    final save = find.byKey(const Key('anniversary.save'));
    expect(t.widget<FilledButton>(save).onPressed, isNull);
    await t.enterText(find.byKey(const Key('anniversary.title')), '初めて会った日');
    await t.pump();
    expect(t.widget<FilledButton>(save).onPressed, isNull);
    await t.tap(find.byKey(const Key('anniversary.date')));
    await t.pumpAndSettle();
    await chooseWheelDate(t); // 今日 (2024-05-01)
    await t.tap(save);
    await t.pumpAndSettle();

    final added = repo.data!.specialDays.single;
    expect(added.kind, SpecialDayKind.other);
    expect(added.title, '初めて会った日');
    expect(added.date, DateTime(2024, 5, 1));
    expect(added.yearly, isTrue);
    expect(added.createdBy, 'me');
    expect(find.byKey(Key('settings.anniversary.${added.id}')), findsOneWidget);
    expect(find.text('2024年5月1日'), findsOneWidget);

    // 押すと直せる
    await tapTile(t, 'settings.anniversary.${added.id}');
    expect(find.text('記念日の編集'), findsOneWidget);
    await t.enterText(find.byKey(const Key('anniversary.title')), '出会った日');
    await t.tap(save);
    await t.pumpAndSettle();
    expect(repo.data!.specialDays.single.title, '出会った日');

    // 消すときは確かめる
    await tapTile(t, 'settings.anniversary.${added.id}');
    await t.tap(find.byKey(const Key('anniversary.delete')));
    await t.pumpAndSettle();
    // 問いを見出しに、結果を説明にし、削除は赤い塗りのボタン
    expect(findDialogTitle('「出会った日」を削除しますか？'), findsOneWidget);
    expect(find.text('相手のカレンダーからも消え、元に戻せません。'), findsOneWidget);
    await t.tap(find.widgetWithText(OutlinedButton, '削除'));
    await t.pumpAndSettle();
    expect(repo.data!.specialDays, isEmpty);
    expect(find.byKey(Key('settings.anniversary.${added.id}')), findsNothing);
  });

  // 文字を大きくして (2 倍)、キーボードで画面の下が隠れても、ダイアログがはみ出さず、保存まで届く
  testWidgets('文字を大きくしてキーボードが出ても、記念日のダイアログがはみ出さない', (t) async {
    final repo = MemoryAppRepository(seededData(withPartner: true));
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    await openSettings(t);
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    t.view.viewInsets = FakeViewPadding(bottom: 300 * t.view.devicePixelRatio);
    addTearDown(t.view.resetViewInsets);
    await t.pumpAndSettle();
    await tapTile(t, 'settings.addAnniversary');
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    await t.ensureVisible(find.byKey(const Key('anniversary.date')));
    expect(find.byKey(const Key('anniversary.save')), findsOneWidget);
  });
}
