// ホームに何を出すか (homeView) を、画面を出さずに確かめる。
import 'package:flutter_test/flutter_test.dart';
import 'package:odekake_techo/domain/home_view.dart';
import 'package:odekake_techo/domain/models.dart';

import '../support/fakes.dart';

Plan plan(String id, DateTime date, {String? startTime}) => Plan(
  id: id,
  title: id,
  date: date,
  createdBy: 'me',
  createdAt: DateTime(2024),
  updatedAt: DateTime(2024),
  startTime: startTime,
);

HomeView view(
  AppData data, {
  Set<String> skipped = const {},
  bool birthday = false,
}) => homeView(
  data,
  DateTime(2024, 5, 10),
  skipped: skipped,
  photosDismissed: const {},
  birthdayPromptDismissed: birthday,
);

void main() {
  final today = DateTime(2024, 5, 10);

  test('次のおでかけは面に出し、これからの一覧には入れない。今日の予定は「今日」に分ける', () {
    final v = view(
      seededData(withPartner: true).copyWith(
        plans: [
          plan('today-late', today, startTime: '18:00'),
          plan('today', today, startTime: '10:00'),
          plan('a', DateTime(2024, 5, 12)),
          plan('b', DateTime(2024, 5, 13)),
          plan('c', DateTime(2024, 5, 14)),
          plan('d', DateTime(2024, 5, 15)),
        ],
      ),
    );
    expect(v.next?.id, 'today');
    expect(v.nextIsToday, isTrue);
    expect(v.justWent, isNull);
    expect(
      [for (final u in v.today) (u as UpcomingPlan).plan.id],
      ['today-late'],
    );
    // これからの予定は近い順に 3 つまで
    expect(
      [for (final u in v.later.whereType<UpcomingPlan>()) u.plan.id],
      ['a', 'b', 'c'],
    );
  });

  test('3 日以内に終わったおでかけは面に「思い出にする」として出し、やることの行には重ねない。「行かなかった」は出さない', () {
    final data = seededData(withPartner: true).copyWith(
      plans: [
        plan('yesterday', DateTime(2024, 5, 9)),
        plan('last-week', DateTime(2024, 5, 3)),
        plan('skipped', DateTime(2024, 5, 8)),
      ],
    );
    final v = view(data, skipped: {'skipped'});
    expect(v.justWent?.id, 'yesterday');
    expect([for (final p in v.makeMemory) p.id], ['last-week']);
  });

  test('記念日は 30 日以内なら「これから」に入る。誕生日の登録の案内は、登録するか閉じるまで出す', () {
    final v = view(seededData(withPartner: true));
    // 付き合って 2024-04-01 から。次の記念日 (100 日など) が 30 日以内なら入る
    for (final u in v.later) {
      expect(u.date.difference(today).inDays, lessThanOrEqualTo(30));
    }
    expect(v.showBirthdayPrompt, isTrue);
    expect(
      view(seededData(withPartner: true), birthday: true).showBirthdayPrompt,
      isFalse,
    );
    final withBirthday = seededData(withPartner: true).copyWith(
      specialDays: [
        SpecialDay(
          id: 'b',
          kind: SpecialDayKind.birthday,
          title: 'さき',
          date: DateTime(1999, 8, 1),
          createdBy: 'me',
          createdAt: DateTime(2024),
          updatedAt: DateTime(2024),
        ),
      ],
    );
    expect(view(withBirthday).showBirthdayPrompt, isFalse);
  });
}
