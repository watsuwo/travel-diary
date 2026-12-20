import { test } from 'node:test';
import assert from 'node:assert/strict';
import {
  addDays,
  addMonthsClamped,
  anniversaryLabel,
  anniversaryOn,
  daysTogether,
  isPersonalPlan,
  localYmd,
  onThisDay,
  scheduledFor,
  specialDayFallsOn,
  specialDayLabel,
  type PairSnapshot,
  type SpecialDayDoc,
} from './schedule.js';
import { buildMessage } from './notify.js';

const tokyo = 'Asia/Tokyo';

test('その人の時間帯での今日', () => {
  const t = new Date('2026-11-26T15:30:00Z'); // 東京は 27 日 0:30、ニューヨークは 26 日 10:30
  assert.equal(localYmd(t, tokyo), '2026-11-27');
  assert.equal(localYmd(t, 'America/New_York'), '2026-11-26');
  assert.equal(addDays('2024-02-28', 1), '2024-02-29');
  assert.equal(addDays('2024-03-01', -1), '2024-02-29');
});

test('付き合って何日目か・月ごとの日 (アプリの anniversary_test と同じ例)', () => {
  assert.equal(daysTogether('2024-04-01', '2024-04-01'), 1);
  assert.equal(daysTogether('2024-04-01', '2024-03-31'), 0);
  assert.equal(addMonthsClamped('2024-01-31', 1), '2024-02-29');
  assert.equal(addMonthsClamped('2023-01-31', 1), '2023-02-28');
});

test('記念日: 月ごと・周年・100 日ごと。重なれば周年 > 月', () => {
  assert.deepEqual(anniversaryOn('2024-04-01', '2024-05-01'), { kind: 'monthly', count: 1 });
  assert.deepEqual(anniversaryOn('2024-04-01', '2025-04-01'), { kind: 'yearly', count: 1 });
  // 4/1 から 100 日目は 7/9
  assert.deepEqual(anniversaryOn('2024-04-01', '2024-07-09'), { kind: 'hundredDays', count: 100 });
  assert.equal(anniversaryOn('2024-04-01', '2024-04-01'), null);
  assert.equal(anniversaryOn('2024-04-01', '2024-05-02'), null);
  // 1/31 に付き合ったら、2 月は月末
  assert.deepEqual(anniversaryOn('2024-01-31', '2024-02-29'), { kind: 'monthly', count: 1 });
  // 月の記念日は 1 年目 (11 か月) まで。日数は 100・200・300・500・1000 と 1000 日ごと (2026-12-20)
  assert.deepEqual(anniversaryOn('2024-04-01', '2025-03-01'), { kind: 'monthly', count: 11 });
  assert.equal(anniversaryOn('2024-04-01', '2025-05-01'), null);
  assert.deepEqual(anniversaryOn('2024-04-01', '2026-04-01'), { kind: 'yearly', count: 2 });
  // 300 日目は 2025/1/25、400 日目 (2025/5/5) は出さない、500 日目は 2025/8/13、1000 日目は 2026/12/26
  assert.deepEqual(anniversaryOn('2024-04-01', '2025-01-25'), { kind: 'hundredDays', count: 300 });
  assert.equal(anniversaryOn('2024-04-01', '2025-05-05'), null);
  assert.deepEqual(anniversaryOn('2024-04-01', '2025-08-13'), { kind: 'hundredDays', count: 500 });
  assert.deepEqual(anniversaryOn('2024-04-01', '2026-12-26'), { kind: 'hundredDays', count: 1000 });
  assert.equal(anniversaryLabel({ kind: 'monthly', count: 3 }, 'ja'), '3か月記念日');
  assert.equal(anniversaryLabel({ kind: 'hundredDays', count: 100 }, 'ja'), '付き合って100日目');
});

test('記念日 (specialDays): 毎年・2/29 生まれ・名前', () => {
  const birthday: SpecialDayDoc = { kind: 'birthday', title: 'けんた', date: '1996-02-29', createdBy: 'b', yearly: true };
  assert.equal(specialDayFallsOn(birthday, '2025-02-28'), true);
  assert.equal(specialDayFallsOn(birthday, '2024-02-29'), true);
  assert.equal(specialDayFallsOn(birthday, '2024-02-28'), false);
  assert.equal(specialDayLabel(birthday, '2024-02-29', 'ja'), 'けんたの28歳の誕生日');
  const once: SpecialDayDoc = { kind: 'other', title: '引っ越し', date: '2024-06-01', createdBy: 'a', yearly: false };
  assert.equal(specialDayFallsOn(once, '2025-06-01'), false);
  const wedding: SpecialDayDoc = { kind: 'other', title: '結婚記念日', date: '2020-10-10', createdBy: 'a', yearly: true };
  assert.equal(specialDayLabel(wedding, '2024-10-10', 'ja'), '結婚記念日(4周年)');
});

test('1年前の今日: 新しい年から。2/29 はうるう年でない年は 2/28', () => {
  const ms = [
    { id: 'a', title: '花火', date: '2022-08-01' },
    { id: 'b', title: '海', date: '2023-08-01' },
    { id: 'c', title: '今年', date: '2024-08-01' },
    { id: 'd', title: 'うるう', date: '2024-02-29' },
  ];
  assert.equal(onThisDay(ms, '2024-08-01')?.id, 'b');
  assert.equal(onThisDay(ms, '2025-02-28')?.id, 'd');
  assert.equal(onThisDay(ms, '2024-08-02'), null);
});

function pair(over: Partial<PairSnapshot> = {}): PairSnapshot {
  return {
    members: ['a', 'b'],
    names: { a: 'さき', b: 'けんた' },
    startedOn: '2024-04-01',
    unpairedAt: null,
    plans: [],
    memories: [],
    specialDays: [],
    ...over,
  };
}
const at = (hour: number, today: string) => ({ hour, today, lang: 'ja' as const, timeZone: tokyo });

test('予定の前日の 20 時に、明日の予定を知らせる', () => {
  const p = pair({ plans: [{ id: 'p1', title: '水族館', date: '2024-05-04' }] });
  assert.deepEqual(scheduledFor('a', p, at(20, '2024-05-03')), [
    { kind: 'planTomorrow', vars: { partner: 'けんた', plan: '水族館', date: '2024-05-04' }, route: 'plan:p1' },
  ]);
  assert.deepEqual(scheduledFor('a', p, at(19, '2024-05-03')), []);
  assert.deepEqual(scheduledFor('a', p, at(20, '2024-05-04')), []);
});

test('明日の予定に開始時刻があれば、いちばん早い予定を時刻付きで知らせる', () => {
  const p = pair({
    plans: [
      { id: 'late', title: '夕ごはん', date: '2024-05-04', startTime: '18:00' },
      { id: 'none', title: 'あとで決める', date: '2024-05-04' },
      { id: 'early', title: '水族館', date: '2024-05-04', startTime: '10:30' },
    ],
  });
  const [item] = scheduledFor('a', p, at(20, '2024-05-03'));
  assert.equal(item.vars.plan, '水族館');
  assert.equal(item.vars.time, '10:30');
  assert.deepEqual(buildMessage('planTomorrow', item.vars, { lang: 'ja', hideContent: false }).body, '5月4日(土) 10:30');
});

test('何日も続く予定は、前日 20 時の知らせは初日の前日だけ、「思い出にする？」は最後の日の翌朝', () => {
  const plans = [{ id: 'trip', title: '京都旅行', date: '2024-05-03', endDate: '2024-05-05' }];
  assert.equal(scheduledFor('a', pair({ plans }), at(20, '2024-05-02'))[0]?.kind, 'planTomorrow');
  assert.deepEqual(scheduledFor('a', pair({ plans }), at(20, '2024-05-03')), []);
  // 旅行の途中 (2 日目の朝) には聞かない
  assert.deepEqual(scheduledFor('a', pair({ plans }), at(9, '2024-05-04')), []);
  assert.equal(scheduledFor('a', pair({ plans }), at(9, '2024-05-06'))[0]?.route, 'plan:trip');
});

test('予定の翌朝 9 時に、まだ思い出にしていなければ「思い出にする？」', () => {
  const plans = [{ id: 'p1', title: '水族館', date: '2024-05-04' }];
  assert.equal(scheduledFor('a', pair({ plans }), at(9, '2024-05-05'))[0]?.kind, 'makeMemory');
  assert.equal(scheduledFor('a', pair({ plans }), at(9, '2024-05-05'))[0]?.route, 'plan:p1');
  const done = pair({ plans, memories: [{ id: 'm1', title: '水族館', date: '2024-05-04', planId: 'p1' }] });
  assert.deepEqual(scheduledFor('a', done, at(9, '2024-05-05')), []);
  // 「行かなかった」を押した予定は聞かない (相手が押していても)
  const skipped = pair({ plans: [{ ...plans[0], skipped: true }] });
  assert.deepEqual(scheduledFor('a', skipped, at(9, '2024-05-05')), []);
});

test('付き合った日を入れていなければ、付き合った日からの記念日は送らない (誕生日などは送る)', () => {
  const none = pair({ startedOn: null });
  assert.deepEqual(scheduledFor('a', none, at(9, '2024-05-01')), []);
  const withBirthday = pair({
    startedOn: null,
    specialDays: [{ kind: 'birthday', title: 'けんた', date: '1996-05-01', createdBy: 'b', yearly: true }],
  });
  const items = scheduledFor('a', withBirthday, at(9, '2024-05-01'));
  assert.equal(items[0].kind, 'specialDay');
  assert.equal(items[0].vars.days, undefined);
});

test('朝の知らせは 1 つだけ: 記念日があれば、思い出にする？・1年前の今日より先', () => {
  const p = pair({
    plans: [{ id: 'p1', title: '水族館', date: '2024-04-30' }],
    memories: [{ id: 'm0', title: '去年の海', date: '2023-05-01' }],
  });
  const items = scheduledFor('a', p, at(9, '2024-05-01'));
  assert.equal(items.length, 1);
  assert.equal(items[0].kind, 'specialDay');
  assert.equal(items[0].vars.label, '1か月記念日');
  assert.deepEqual(buildMessage('specialDay', items[0].vars, { lang: 'ja', hideContent: false }), {
    title: '今日は1か月記念日です',
    body: '付き合って31日目',
  });
  // 記念日がない日は、思い出にする？ が 1年前の今日より先
  const next = scheduledFor('a', pair({ plans: [{ id: 'p1', title: '水族館', date: '2024-05-01' }], memories: p.memories }), at(9, '2024-05-02'));
  assert.equal(next[0].kind, 'makeMemory');
});

test('誕生日は相手にだけ: 当日と、7 日前・前日', () => {
  const p = pair({ specialDays: [{ kind: 'birthday', title: 'けんた', date: '1996-06-10', createdBy: 'b', yearly: true }] });
  // 本人 (b) には送らない
  assert.deepEqual(scheduledFor('b', p, at(9, '2024-06-10')), []);
  assert.equal(scheduledFor('a', p, at(9, '2024-06-10'))[0].vars.label, 'けんたの28歳の誕生日');
  assert.deepEqual(scheduledFor('a', p, at(9, '2024-06-03'))[0], {
    kind: 'specialDaySoon',
    vars: { partner: 'けんた', days: 7, date: '2024-06-10' },
    route: 'home',
  });
  assert.equal(scheduledFor('a', p, at(9, '2024-06-09'))[0].vars.days, 1);
  assert.deepEqual(scheduledFor('a', p, at(9, '2024-06-05')), []);
});

test('解除したら、削除の 3 日前の朝の予告だけを送る', () => {
  const p = pair({ unpairedAt: new Date('2024-05-01T03:00:00Z'), plans: [{ id: 'p1', title: '水族館', date: '2024-05-28' }] });
  assert.equal(scheduledFor('a', p, at(9, '2024-05-28'))[0]?.kind, 'deletionSoon');
  assert.deepEqual(scheduledFor('a', p, at(9, '2024-05-27')), []);
  assert.deepEqual(scheduledFor('a', p, at(20, '2024-05-27')), [], '解除したら予定の前日は送らない');
});

test('相手がまだいなければ送らない', () => {
  assert.deepEqual(scheduledFor('a', pair({ members: ['a'] }), at(9, '2024-05-01')), []);
});

test('個人の予定 (owner) は、前日 20 時の知らせも「思い出にする？」も送らない', () => {
  const plans = [
    { id: 'dentist', title: '歯医者', date: '2024-05-04', owner: 'a' },
    { id: 'p1', title: '水族館', date: '2024-05-04' },
  ];
  // 同じ日のふたりの予定だけを知らせる
  assert.equal(scheduledFor('a', pair({ plans }), at(20, '2024-05-03'))[0]?.route, 'plan:p1');
  assert.equal(scheduledFor('b', pair({ plans }), at(9, '2024-05-05'))[0]?.route, 'plan:p1');
  const personalOnly = pair({ plans: [plans[0]] });
  assert.deepEqual(scheduledFor('a', personalOnly, at(20, '2024-05-03')), []);
  assert.deepEqual(scheduledFor('a', personalOnly, at(9, '2024-05-05')), []);
  assert.equal(isPersonalPlan({ owner: 'a' }), true);
  assert.equal(isPersonalPlan({ owner: '' }), false);
  assert.equal(isPersonalPlan({}), false);
});
