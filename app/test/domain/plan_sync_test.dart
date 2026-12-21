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
  List<Memory> memories = const [],
  Set<String> selected = const {'date'},
  int maxAdds = maxSyncAddsPerRun,
}) => planSync(
  events: events,
  selectedCalendars: selected,
  links: links,
  ignored: ignored,
  plans: plans,
  memories: memories,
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

  test('元が変わったら、変わった項目だけを上書きする。アプリで直したほかの項目・行きたい場所・行かなかった・メモは残す', () {
    final before = ev('a', '水族館', DateTime(2024, 5, 4), time: '13:00');
    final after = ev('a', '水族館', DateTime(2024, 5, 4), time: '15:00');
    // アプリで名前を直し、行きたい場所を付け、「行かなかった」にしてある
    final p = Plan(
      id: 'p1',
      title: '水族館 (イルカショー)',
      date: DateTime(2024, 5, 4),
      startTime: '13:00',
      createdBy: 'you',
      createdAt: today,
      updatedAt: today,
      placeIds: const ['place1'],
      address: '江ノ島',
      skipped: true,
      memo: 'チケットは駅で受け取る',
    );
    final r = run(
      events: [after],
      links: {'a': link('p1', before)},
      plans: [p],
    );
    final u = r.updates.single;
    expect(u.id, 'p1');
    expect(u.startTime, '15:00');
    expect(u.title, '水族館 (イルカショー)');
    expect(u.date, DateTime(2024, 5, 4));
    expect(u.placeIds, ['place1']);
    expect(u.address, '江ノ島');
    expect(u.skipped, isTrue);
    expect(u.memo, 'チケットは駅で受け取る');
    expect(u.createdBy, 'you');
    expect(r.links['a']!.fingerprint, syncFingerprint(after));
  });

  test('元で日付を動かしたら、初日と最後の日をいっしょに直す', () {
    final before = ev(
      'a',
      '旅行',
      DateTime(2024, 5, 4),
      lastDay: DateTime(2024, 5, 5),
    );
    final after = ev(
      'a',
      '旅行',
      DateTime(2024, 5, 11),
      lastDay: DateTime(2024, 5, 12),
    );
    final r = run(
      events: [after],
      links: {'a': link('p1', before)},
      plans: [plan('p1', '旅行', DateTime(2024, 5, 4))],
    );
    expect(r.updates.single.date, DateTime(2024, 5, 11));
    expect(r.updates.single.lastDay, DateTime(2024, 5, 12));
  });

  test('前の記録が読めない形なら、写す項目を全部上書きする', () {
    final after = ev('a', '水族館', DateTime(2024, 5, 4), time: '15:00');
    final r = run(
      events: [after],
      links: {
        'a': const SyncLink(planId: 'p1', calendarId: 'date', fingerprint: 'x'),
      },
      plans: [plan('p1', '別の名前', DateTime(2024, 5, 3))],
    );
    expect(r.updates.single.title, '水族館');
    expect(r.updates.single.date, DateTime(2024, 5, 4));
    expect(r.updates.single.startTime, '15:00');
  });

  test('元で消したこれからの予定は消す。過ぎた予定・チェックを外したカレンダーの予定は消さずに結び付けを外す', () {
    final future = ev('a', '水族館', DateTime(2024, 5, 4));
    final past = ev('b', '映画', DateTime(2024, 4, 20));
    final other = ev('c', '仕事', DateTime(2024, 5, 8), calendar: 'work');
    // 同じカレンダーに、ほかの予定は読めている
    final kept = ev('k', '映画', DateTime(2024, 6, 1));
    final r = run(
      events: [kept],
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
    expect(r.links.keys, isNot(contains(anyOf('a', 'b', 'c'))));
  });

  test('カレンダーから予定が 1 つも読めなかったときは、消さずに結び付けを残す (読み込みの途中かもしれない)', () {
    final e = ev('a', '水族館', DateTime(2024, 5, 4));
    final r = run(
      events: const [],
      links: {'a': link('p1', e)},
      plans: [plan('p1', '水族館', DateTime(2024, 5, 4))],
    );
    expect(r.deletes, isEmpty);
    expect(r.links['a'], link('p1', e));
  });

  test('行きたい場所を付けた・思い出にした予定は、元で消しても消さずに結び付けを外す', () {
    final withPlace = ev('a', '水族館', DateTime(2024, 5, 4));
    final withMemory = ev('b', '花火', DateTime(2024, 5, 1));
    final kept = ev('k', '映画', DateTime(2024, 6, 1));
    final p1 = Plan(
      id: 'p1',
      title: '水族館',
      date: DateTime(2024, 5, 4),
      createdBy: 'you',
      createdAt: today,
      updatedAt: today,
      placeIds: const ['place1'],
    );
    final r = run(
      events: [kept],
      links: {'a': link('p1', withPlace), 'b': link('p2', withMemory)},
      plans: [p1, plan('p2', '花火', DateTime(2024, 5, 1))],
      memories: [
        Memory(
          id: 'm1',
          title: '花火',
          date: DateTime(2024, 5, 1),
          createdBy: 'me',
          createdAt: today,
          updatedAt: today,
          planId: 'p2',
        ),
      ],
    );
    expect(r.deletes, isEmpty);
    expect(r.links.keys, isNot(contains(anyOf('a', 'b'))));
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
