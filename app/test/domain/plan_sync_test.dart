// 予定の同期: 読んだ予定と前の記録から、足す・直す・消すを決める (docs/DESIGN.md「07 予定の同期」)。
import 'package:flutter_test/flutter_test.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/domain/plan_import.dart';
import 'package:odekake_techo/domain/plan_sync.dart';

final today = DateTime(2024, 5, 1);

ExternalEvent ev(
  String id,
  String title,
  DateTime date, {
  DateTime? lastDay,
  String? time,
  String calendar = 'date',
}) => ExternalEvent(
  id: id,
  title: title,
  date: date,
  lastDay: lastDay ?? date,
  startTime: time,
  calendarId: calendar,
);

Plan plan(String id, String title, DateTime date, {String? time}) => Plan(
  id: id,
  title: title,
  date: date,
  startTime: time,
  createdBy: 'me',
  createdAt: today,
  updatedAt: today,
);

SyncLink link(String planId, ExternalEvent e) => SyncLink(
  planId: planId,
  calendarId: e.calendarId,
  fingerprint: syncFingerprint(e),
);

PlanSyncResult run({
  required List<ExternalEvent> events,
  Map<String, SyncLink> links = const {},
  Set<String> ignored = const {},
  List<Plan> plans = const [],
  Set<String> selected = const {'date'},
  int maxAdds = maxSyncAddsPerRun,
}) => planSync(
  events: events,
  selectedCalendars: selected,
  links: links,
  ignored: ignored,
  plans: plans,
  today: today,
  maxAdds: maxAdds,
);

void main() {
  test('はじめて見た予定は足す。名前のない予定・15 日以上の予定は足さない', () {
    final r = run(
      events: [
        ev('a', '水族館', DateTime(2024, 5, 4)),
        ev('b', ' ', DateTime(2024, 5, 5)),
        ev('c', '長い', DateTime(2024, 5, 6), lastDay: DateTime(2024, 5, 20)),
      ],
    );
    expect(r.adds.map((e) => e.id), ['a']);
    expect(r.updates, isEmpty);
    expect(r.deletes, isEmpty);
  });

  test('元が変わっていなければ何もしない (アプリで直した内容を残す)', () {
    final e = ev('a', '水族館', DateTime(2024, 5, 4), time: '13:00');
    final r = run(
      events: [e],
      links: {'a': link('p1', e)},
      // アプリで時刻を 15:00 に直してある
      plans: [plan('p1', '水族館', DateTime(2024, 5, 4), time: '15:00')],
    );
    expect(r.changesPlans, isFalse);
    expect(r.links['a'], link('p1', e));
  });

  test('元が変わったら上書きする', () {
    final before = ev('a', '水族館', DateTime(2024, 5, 4), time: '13:00');
    final after = ev('a', '水族館', DateTime(2024, 5, 4), time: '15:00');
    final p = plan('p1', '水族館', DateTime(2024, 5, 4), time: '13:00');
    final r = run(
      events: [after],
      links: {'a': link('p1', before)},
      plans: [p],
    );
    expect(r.updates.single.$1, p);
    expect(r.updates.single.$2, after);
    expect(r.links['a']!.fingerprint, syncFingerprint(after));
  });

  test('元で消したこれからの予定は消す。過ぎた予定・チェックを外したカレンダーの予定は消さずに結び付けを外す', () {
    final future = ev('a', '水族館', DateTime(2024, 5, 4));
    final past = ev('b', '映画', DateTime(2024, 4, 20));
    final other = ev('c', '仕事', DateTime(2024, 5, 8), calendar: 'work');
    final r = run(
      events: const [],
      links: {
        'a': link('p1', future),
        'b': link('p2', past),
        'c': link('p3', other),
      },
      plans: [
        plan('p1', '水族館', DateTime(2024, 5, 4)),
        plan('p2', '映画', DateTime(2024, 4, 20)),
        plan('p3', '仕事', DateTime(2024, 5, 8)),
      ],
    );
    expect(r.deletes, ['p1']);
    expect(r.links, isEmpty);
  });

  test('アプリで消した予定は、また足さない', () {
    final e = ev('a', '水族館', DateTime(2024, 5, 4));
    final r = run(events: [e], links: {'a': link('p1', e)});
    expect(r.adds, isEmpty);
    expect(r.ignored, {'a'});
    // 次の同期でも足さない。元から消えたら覚えておくのもやめる
    expect(run(events: [e], ignored: {'a'}).adds, isEmpty);
    expect(run(events: const [], ignored: {'a'}).ignored, isEmpty);
  });

  test('同じ名前・同じ初日の予定がもうあれば、足さずに結び付ける', () {
    final e = ev('a', '水族館', DateTime(2024, 5, 4));
    final r = run(
      events: [e],
      plans: [plan('p1', '水族館', DateTime(2024, 5, 4))],
    );
    expect(r.adds, isEmpty);
    expect(r.links['a']?.planId, 'p1');
  });

  test('1 回に足すのは上限まで', () {
    final r = run(
      events: [
        for (var i = 0; i < 5; i++) ev('e$i', '予定$i', DateTime(2024, 5, 2 + i)),
      ],
      maxAdds: 3,
    );
    expect(r.adds.map((e) => e.id), ['e0', 'e1', 'e2']);
  });
}
