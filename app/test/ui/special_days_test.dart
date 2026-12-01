// 誕生日: ホームの案内から登録し、カレンダーとホームに出る。設定でふたりの誕生日を見られ、自分の分を直せる。
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:odekake_techo/data/hint_store.dart';
import 'package:odekake_techo/domain/models.dart';

import '../support/fakes.dart';
import 'calendar_sync_test.dart' show openSettings, tapTile;
import 'flow_test.dart' show openTab;

AppData withBirthdays(List<SpecialDay> days) =>
    seededData(withPartner: true).copyWith(specialDays: days);

SpecialDay birthday(
  String id,
  String name,
  DateTime date, {
  String by = 'me',
}) => SpecialDay(
  id: id,
  kind: SpecialDayKind.birthday,
  title: name,
  date: date,
  createdBy: by,
);

/// 誕生日の案内は、今日の質問より下にあるので、見えるところまで送る。
Future<void> showPrompt(WidgetTester t) async {
  await t.scrollUntilVisible(
    find.byKey(const Key('home.birthdayPrompt')),
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await t.pumpAndSettle();
}

void main() {
  testWidgets('ホームの案内から誕生日を登録すると、案内が消えてホームに出る', (t) async {
    final repo = MemoryAppRepository(seededData(withPartner: true));
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    await showPrompt(t);

    expect(find.byKey(const Key('home.birthdayPrompt')), findsOneWidget);
    await t.tap(find.byKey(const Key('home.birthdayPrompt.add')));
    await t.pumpAndSettle();

    // 日付を選ぶだけで登録する (はじめの日付は今日の 25 年前)。名前は自分の呼び名
    await t.tap(find.text('OK'));
    await t.pumpAndSettle();

    final saved = repo.data!.specialDays.single;
    expect(saved.kind, SpecialDayKind.birthday);
    expect(saved.title, 'さき');
    expect(saved.date, DateTime(1999, 5, 1));
    expect(saved.createdBy, 'me');
    expect(saved.yearly, isTrue);
    expect(find.byKey(const Key('home.birthdayPrompt')), findsNothing);
    // 今日が誕生日。年齢が出る
    expect(find.textContaining('さきの25歳の誕生日'), findsOneWidget);
  });

  testWidgets('「あとで」で案内を閉じると、記録して、次からも出さない', (t) async {
    final repo = MemoryAppRepository(seededData(withPartner: true));
    final hints = MemoryHintStore();
    await t.pumpWidget(testApp(testOverrides(repo: repo, hints: hints)));
    await t.pumpAndSettle();
    await showPrompt(t);

    await t.tap(find.byKey(const Key('home.birthdayPrompt.later')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('home.birthdayPrompt')), findsNothing);
    expect(hints.dismissed, contains('birthdayPrompt'));
  });

  testWidgets('自分の誕生日を登録済みなら、案内を出さない', (t) async {
    final repo = MemoryAppRepository(
      withBirthdays([birthday('a', 'さき', DateTime(1999, 8, 1))]),
    );
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('home.birthdayPrompt')), findsNothing);
  });

  testWidgets('相手の誕生日だけを登録していても、自分の分の案内は出す', (t) async {
    final repo = MemoryAppRepository(
      withBirthdays([birthday('b', 'けんた', DateTime(1998, 8, 1), by: 'you')]),
    );
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('home.birthdayPrompt')), findsOneWidget);
  });

  testWidgets('1 か月以内の誕生日は、次のおでかけとは別の行でホームに出す', (t) async {
    final repo = MemoryAppRepository(
      withBirthdays([birthday('a', 'さき', DateTime(1999, 5, 10))]),
    );
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('home.nextSpecialDay')), findsOneWidget);
    expect(find.textContaining('さきの25歳の誕生日'), findsOneWidget);
    // 次のおでかけの面の中には、記念日を書かない
    expect(
      find.descendant(
        of: find.byKey(const Key('home.hero')),
        matching: find.textContaining('誕生日'),
      ),
      findsNothing,
    );
  });

  testWidgets('1 か月より先の誕生日は、ホームに出さない', (t) async {
    final repo = MemoryAppRepository(
      withBirthdays([birthday('a', 'さき', DateTime(1999, 12, 10))]),
    );
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('home.nextSpecialDay')), findsNothing);
  });

  testWidgets('カレンダーの記念日の日に、誕生日の名前が出る', (t) async {
    final repo = MemoryAppRepository(
      withBirthdays([birthday('a', 'けんた', DateTime(1998, 5, 20), by: 'you')]),
    );
    // 月の表の下の選んだ日の欄まで、一度に描く
    t.view.physicalSize = const Size(800, 1800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    await openTab(t, 'カレンダー');

    await t.tap(find.byKey(const Key('calendar.day.5-20')));
    await t.pumpAndSettle();
    expect(find.textContaining('けんたの26歳の誕生日'), findsOneWidget);
  });

  testWidgets('設定にふたりの誕生日を出し、自分の分だけ直せる', (t) async {
    final repo = MemoryAppRepository(
      withBirthdays([
        birthday('a', 'さき', DateTime(1999, 8, 1)),
        birthday('b', 'けんた', DateTime(1998, 5, 20), by: 'you'),
      ]),
    );
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    await openSettings(t);

    final partner = find.byKey(const Key('settings.birthday.partner'));
    await t.scrollUntilVisible(
      partner,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await t.pumpAndSettle();
    expect(
      find.descendant(of: partner, matching: find.text('けんたの誕生日')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: partner, matching: find.text('1998年5月20日')),
      findsOneWidget,
    );
    // 相手の分は押しても何も開かない
    await t.tap(partner);
    await t.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsNothing);

    expect(find.text('1999年8月1日'), findsOneWidget);
    await tapTile(t, 'settings.birthday.me');
    expect(find.byType(DatePickerDialog), findsOneWidget);
    await t.tap(find.text('15'));
    await t.tap(find.text('OK'));
    await t.pumpAndSettle();
    final mine = repo.data!.specialDays.firstWhere((d) => d.createdBy == 'me');
    expect(mine.id, 'a');
    expect(mine.date, DateTime(1999, 8, 15));
    expect(repo.data!.specialDays, hasLength(2));
    expect(find.text('1999年8月15日'), findsOneWidget);
  });

  testWidgets('自分の誕生日がなければ「未設定」と出し、設定から登録できる', (t) async {
    final repo = MemoryAppRepository(seededData(withPartner: true));
    await t.pumpWidget(testApp(testOverrides(repo: repo)));
    await t.pumpAndSettle();
    await openSettings(t);

    final me = find.byKey(const Key('settings.birthday.me'));
    await t.scrollUntilVisible(
      me,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await t.pumpAndSettle();
    expect(find.descendant(of: me, matching: find.text('未設定')), findsOneWidget);
    await tapTile(t, 'settings.birthday.me');
    await t.tap(find.text('OK'));
    await t.pumpAndSettle();
    final saved = repo.data!.specialDays.single;
    expect(saved.kind, SpecialDayKind.birthday);
    expect(saved.title, 'さき');
    expect(saved.createdBy, 'me');
  });
}
