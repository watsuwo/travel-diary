// 07 予定の取り込み: 予定の追加のシートから、端末のカレンダー・.ics のファイルの予定を選んで足す (docs/DESIGN.md「07 予定の取り込み」)。
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/data/calendar_file_picker.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/domain/plan_import.dart';

import '../support/fakes.dart';
import 'flow_test.dart' show openTab;

Future<void> openImport(WidgetTester t) async {
  await openTab(t, 'カレンダー');
  await t.tap(find.byKey(const Key('calendar.add')));
  await t.pumpAndSettle();
  // シートの下の方にあるので、送って出す
  await t.ensureVisible(find.byKey(const Key('plan.import')));
  await t.pumpAndSettle();
  await t.tap(find.byKey(const Key('plan.import')));
  await t.pumpAndSettle();
  expect(find.text('予定の取り込み'), findsOneWidget);
}

Future<void> tapKey(WidgetTester t, String key) async {
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

/// ホームのカレンダーに 3 つ (うち 1 つは先月)、祝日のカレンダーに 1 つ。
FakeCalendarSource deviceCalendar({bool access = true, bool grant = true}) =>
    FakeCalendarSource(
      access: access,
      grant: grant,
      importable: {
        'home': [
          ExternalEvent(
            id: 'aquarium',
            title: '水族館',
            date: DateTime(2024, 5, 4),
            lastDay: DateTime(2024, 5, 4),
            startTime: '13:00',
            location: '江の島',
          ),
          ExternalEvent(
            id: 'trip',
            title: '箱根旅行',
            date: DateTime(2024, 5, 11),
            lastDay: DateTime(2024, 5, 12),
          ),
          ExternalEvent(
            id: 'past',
            title: '先月の映画',
            date: DateTime(2024, 4, 20),
            lastDay: DateTime(2024, 4, 20),
          ),
        ],
        'holidays': [
          ExternalEvent(
            id: 'holiday',
            title: 'こどもの日',
            date: DateTime(2024, 5, 5),
            lastDay: DateTime(2024, 5, 5),
          ),
        ],
      },
    );

void main() {
  testWidgets('端末のカレンダーの予定から選んだものだけを、予定に足す。祝日のカレンダーと過ぎた予定ははじめは出さない', (t) async {
    final repo = MemoryAppRepository(seededData(withPartner: true));
    final calendar = deviceCalendar();
    await t.pumpWidget(testApp(testOverrides(repo: repo, calendar: calendar)));
    await t.pumpAndSettle();
    await openImport(t);
    await tapKey(t, 'planImport.device');

    expect(calendar.importRead.last, ['home']);
    expect(find.text('水族館'), findsOneWidget);
    expect(find.text('箱根旅行'), findsOneWidget);
    expect(find.text('先月の映画'), findsNothing);
    expect(find.text('こどもの日'), findsNothing);
    expect(find.text('0件を追加'), findsOneWidget);

    await tapKey(t, 'planImport.event.aquarium');
    await tapKey(t, 'planImport.submit');

    final plan = repo.data!.plans.single;
    expect(plan.title, '水族館');
    expect(plan.date, DateTime(2024, 5, 4));
    expect(plan.startTime, '13:00');
    expect(plan.address, '江の島');
    expect(plan.createdBy, 'me');
    // 取り込みの画面も追加のシートも閉じ、件数を知らせる
    expect(find.text('予定の取り込み'), findsNothing);
    expect(find.text('予定の追加'), findsNothing);
    expect(find.text('予定を1件追加しました'), findsOneWidget);
  });

  testWidgets('過ぎた予定も表示でき、すべて選択で選べるものだけを選ぶ。足した予定は追加済みになる', (t) async {
    final repo = MemoryAppRepository(seededData(withPartner: true));
    await t.pumpWidget(
      testApp(testOverrides(repo: repo, calendar: deviceCalendar())),
    );
    await t.pumpAndSettle();
    await openImport(t);
    await tapKey(t, 'planImport.device');
    await tapKey(t, 'planImport.showPast');
    expect(find.text('先月の映画'), findsOneWidget);
    await tapKey(t, 'planImport.selectAll');
    expect(find.text('3件を追加'), findsOneWidget);
    await tapKey(t, 'planImport.submit');
    expect(repo.data!.plans.map((p) => p.title).toSet(), {
      '水族館',
      '箱根旅行',
      '先月の映画',
    });
    final trip = repo.data!.plans.firstWhere((p) => p.title == '箱根旅行');
    expect(trip.lastDay, DateTime(2024, 5, 12));

    // もう一度開くと、どれも追加済みで選べない
    await openImport(t);
    await tapKey(t, 'planImport.device');
    expect(find.textContaining('追加済み'), findsNWidgets(2));
    expect(find.byKey(const Key('planImport.selectAll')), findsNothing);
  });

  testWidgets('カレンダーの許可がなければ、許可を求め、断られたら設定を開く知らせを出す', (t) async {
    final repo = MemoryAppRepository(seededData(withPartner: true));
    final calendar = deviceCalendar(access: false, grant: false);
    await t.pumpWidget(testApp(testOverrides(repo: repo, calendar: calendar)));
    await t.pumpAndSettle();
    await openImport(t);
    await tapKey(t, 'planImport.device');
    expect(calendar.requests, 1);
    expect(calendar.importRead, isEmpty);
    expect(find.text('カレンダーへのアクセスが許可されていません'), findsOneWidget);
    await t.tap(find.text('設定を開く'));
    await t.pumpAndSettle();
    expect(calendar.settingsOpened, 1);
  });

  testWidgets('.ics のファイルを読んで選べる。読めないファイル・大きすぎるファイルは知らせる', (t) async {
    final repo = MemoryAppRepository(seededData(withPartner: true));
    final file = FakeCalendarFilePicker('not a calendar');
    await t.pumpWidget(testApp(testOverrides(repo: repo, calendarFile: file)));
    await t.pumpAndSettle();
    await openImport(t);

    await tapKey(t, 'planImport.file');
    expect(find.text('ファイルを読めませんでした。.ics のファイルを選んでください。'), findsOneWidget);

    file.error = const CalendarFileTooLarge();
    await tapKey(t, 'planImport.file');
    expect(find.text('ファイルが大きすぎます。10MBまでのファイルを選んでください。'), findsOneWidget);

    file
      ..error = null
      ..text =
          'BEGIN:VCALENDAR\r\nBEGIN:VEVENT\r\nUID:x\r\nSUMMARY:花火大会\r\n'
          'DTSTART:20240727T190000\r\nDTEND:20240727T210000\r\nEND:VEVENT\r\nEND:VCALENDAR\r\n';
    await tapKey(t, 'planImport.file');
    expect(find.text('花火大会'), findsOneWidget);
    await t.tap(find.text('花火大会'));
    await t.pumpAndSettle();
    await tapKey(t, 'planImport.submit');
    final plan = repo.data!.plans.single;
    expect(plan.title, '花火大会');
    expect(plan.date, DateTime(2024, 7, 27));
    expect(plan.startTime, '19:00');
  });

  testWidgets('予定の編集のシートには取り込みの入口を出さない', (t) async {
    final data = seededData(withPartner: true).copyWith(
      plans: [
        Plan(
          id: 'p1',
          title: '水族館',
          date: DateTime(2024, 5, 4),
          createdBy: 'me',
          createdAt: DateTime(2024, 4, 1),
          updatedAt: DateTime(2024, 4, 1),
        ),
      ],
    );
    await t.pumpWidget(testApp(testOverrides(repo: MemoryAppRepository(data))));
    await t.pumpAndSettle();
    await openTab(t, 'カレンダー');
    final row = find.byKey(const Key('calendar.plan.p1'));
    await t.ensureVisible(row);
    await t.pumpAndSettle();
    await t.tap(row);
    await t.pumpAndSettle();
    await tapKey(t, 'planDetail.more');
    await tapKey(t, 'planDetail.edit');
    expect(find.text('予定の編集'), findsOneWidget);
    expect(find.byKey(const Key('plan.import')), findsNothing);
  });
}
