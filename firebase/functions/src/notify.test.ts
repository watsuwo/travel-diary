import { test } from 'node:test';
import assert from 'node:assert/strict';
import {
  buildMessage,
  coalesce,
  COALESCE_MS,
  formatDay,
  isQuiet,
  localHour,
  mergeQueued,
  parseSettings,
  partnerName,
  partnerOf,
  routeFor,
  wants,
  pairTargets,
  questionTargets,
  creationTarget,
  pairAllows,
  type NotificationKind,
} from './notify.js';

const ja = { lang: 'ja' as const, hideContent: false };
const jaHidden = { lang: 'ja' as const, hideContent: true };

test('設定: 形の違う値は既定にし、書いていない種類はオンとして読む', () => {
  const s = parseSettings({ lang: 'fr', timeZone: 'Not/AZone', hideContent: 'yes', categories: { partner: false, x: false, questions: 'no' } });
  assert.deepEqual(s, { lang: 'ja', timeZone: 'Asia/Tokyo', hideContent: false, categories: { partner: false } });
  assert.equal(wants('placeSaved', s), false);
  assert.equal(wants('partnerAnswered', s), true);
  assert.deepEqual(parseSettings(undefined).categories, {});
});

test('解除・参加・削除の予告はオフにできない', () => {
  const allOff = parseSettings({ categories: { partner: false, planReminder: false, makeMemory: false, specialDays: false, questions: false, onThisDay: false, always: false } });
  for (const k of ['unpaired', 'partnerJoined', 'deletionSoon'] as NotificationKind[]) {
    assert.equal(wants(k, allOff), true, k);
  }
  assert.equal(wants('placeSaved', allOff), false);
});

test('鳴らさない時間は、その人の時間帯の 22 時から 8 時', () => {
  // 2026-11-26T13:00Z は東京で 22 時、ニューヨークで 8 時
  const t = new Date('2026-11-26T13:00:00Z');
  assert.equal(localHour(t, 'Asia/Tokyo'), 22);
  assert.equal(isQuiet(t, 'Asia/Tokyo'), true);
  assert.equal(isQuiet(t, 'America/New_York'), false);
  assert.equal(isQuiet(new Date('2026-11-26T22:59:59Z'), 'Asia/Tokyo'), true); // 7:59
  assert.equal(isQuiet(new Date('2026-11-26T23:00:00Z'), 'Asia/Tokyo'), false); // 8:00
});

test('日付は言語に合わせて書く', () => {
  assert.equal(formatDay('2024-05-04', 'ja'), '5月4日(土)');
  assert.equal(formatDay('2024-05-04', 'en'), 'Sat, May 4');
});

test('中身を出すときは名前を出し、出さないときは出さない', () => {
  const v = { partner: 'けんた', place: '海辺のカフェ', plan: '水族館', memory: '水族館', date: '2024-05-04' };
  assert.deepEqual(buildMessage('placeSaved', v, ja), { title: 'けんたが行きたい場所を保存しました', body: '海辺のカフェ' });
  assert.deepEqual(buildMessage('planAdded', v, ja), { title: 'けんたが予定を入れました', body: '5月4日(土) 水族館' });
  // 何日も続く予定は、初日から最後の日まで
  assert.equal(buildMessage('planAdded', { ...v, endDate: '2024-05-06' }, ja).body, '5月4日(土)〜5月6日(月) 水族館');
  assert.equal(buildMessage('planAdded', { ...v, endDate: '2024-05-06' }, { lang: 'en', hideContent: false }).body, 'Sat, May 4 – Mon, May 6 水族館');
  assert.equal(buildMessage('planAdded', { ...v, endDate: '2024-05-04' }, ja).body, '5月4日(土) 水族館');
  // 何年前かは、その年数で言う
  assert.equal(buildMessage('onThisDay', { ...v, memory: '花火大会', years: 1 }, ja).title, '1年前の今日は「花火大会」の日でした');
  assert.equal(buildMessage('onThisDay', { ...v, memory: '花火大会', years: 3 }, ja).title, '3年前の今日は「花火大会」の日でした');
  assert.equal(buildMessage('onThisDay', { ...v, memory: '花火大会', years: 3 }, { lang: 'en', hideContent: false }).title, '3 years ago today: 花火大会');
  for (const k of ['placeSaved', 'planAdded', 'memoryAdded', 'planTomorrow', 'makeMemory', 'specialDaySoon', 'specialDay', 'onThisDay'] as NotificationKind[]) {
    const m = buildMessage(k, { ...v, label: 'けんたの誕生日', days: 7 }, jaHidden);
    const text = m.title + m.body;
    for (const secret of ['海辺のカフェ', '水族館', 'けんたの誕生日']) {
      assert.equal(text.includes(secret), false, `${k} に ${secret} が出ている: ${text}`);
    }
  }
});

test('1年前の通知は写真がない思い出にも使え、中身を隠すと本文も出さない', () => {
  const v = { partner: 'けんた', memory: '海辺を散歩' };
  assert.equal(buildMessage('onThisDay', v, ja).body, 'その日の思い出を見返せます。');
  assert.equal(buildMessage('onThisDay', v, { lang: 'en', hideContent: false }).body, 'Look back on that day together.');
  assert.equal(buildMessage('onThisDay', v, jaHidden).body, '');
});

test('まとめた保存は件数を出す', () => {
  assert.deepEqual(buildMessage('placeSaved', { partner: 'さき', place: '海辺のカフェ', count: 3 }, ja), {
    title: 'さきが行きたい場所を3件保存しました',
    body: '海辺のカフェほか',
  });
  assert.equal(buildMessage('placeSaved', { partner: 'Saki', place: 'Cafe', count: 3 }, { lang: 'en', hideContent: false }).title, 'Saki saved 3 places');
});

test('文面に「さん」と「マッチ」を使わない (docs/glossary.md)', () => {
  const kinds: NotificationKind[] = ['partnerJoined', 'placeSaved', 'planAdded', 'memoryAdded', 'partnerAnswered', 'revealed', 'unpaired', 'planTomorrow', 'makeMemory', 'specialDaySoon', 'specialDay', 'onThisDay', 'deletionSoon'];
  for (const k of kinds) {
    for (const hideContent of [false, true]) {
      const m = buildMessage(k, { partner: 'けんた', place: 'カフェ', plan: '水族館', memory: '水族館', date: '2024-05-04', label: '記念日', days: 7, count: 2 }, { lang: 'ja', hideContent });
      const text = m.title + m.body;
      assert.equal(/さん|マッチ|undefined/.test(text), false, `${k}: ${text}`);
    }
  }
});

test('押した先: 1 件なら場所、まとめたら一覧', () => {
  assert.equal(routeFor('placeSaved', { placeId: 'p1' }), 'place:p1');
  assert.equal(routeFor('partnerAnswered', {}), 'answer');
  assert.equal(routeFor('revealed', {}), 'questions');
  assert.equal(routeFor('placeSaved', { placeId: 'p1', count: 2 }), 'places');
  assert.equal(routeFor('planAdded', { date: '2024-05-04', planId: 'plan1' }), 'plan:plan1');
  assert.equal(routeFor('planAdded', { date: '2024-05-04', planId: 'plan1', count: 2 }), 'calendar:2024-05-04');
  assert.equal(routeFor('planAdded', { date: '2024-05-04' }), 'calendar:2024-05-04');
  assert.equal(routeFor('planTomorrow', { date: '2024-05-04', planId: 'plan1' }), 'plan:plan1');
  assert.equal(routeFor('makeMemory', { planId: 'plan1' }), 'plan:plan1');
  assert.equal(routeFor('unpaired', {}), 'home');
});

test('30 分のあいだの保存はまとめ、過ぎたら数え直す', () => {
  const a = coalesce(undefined, 'カフェ', 0);
  const b = coalesce(a, 'パン屋', COALESCE_MS - 1);
  assert.deepEqual(b, { since: 0, count: 2, firstPlace: 'カフェ' });
  assert.deepEqual(coalesce(b, '水族館', COALESCE_MS), { since: COALESCE_MS, count: 1, firstPlace: '水族館' });
});

test('続けて入れた予定はまとめ、最初の予定の名前と日を残す', () => {
  const a = coalesce(undefined, '水族館', 0, { date: '2024-05-04', endDate: '2024-05-04' });
  const b = coalesce(a, '映画', 1000, { date: '2024-05-11', endDate: '2024-05-11' });
  assert.deepEqual(b, { since: 0, count: 2, firstPlace: '水族館', firstDate: '2024-05-04', firstEndDate: '2024-05-04' });
  // 日がなければ項目を書かない (Firestore に undefined は書けない)
  assert.deepEqual(Object.keys(coalesce(undefined, '水族館', 0, {})).sort(), ['count', 'firstPlace', 'since']);
});

test('まとめた予定の通知は件数を出し、中身を出さない設定では名前も件数も出さない', () => {
  const v = { partner: 'けんた', plan: '水族館', date: '2024-05-04', count: 3 };
  assert.deepEqual(buildMessage('planAdded', v, ja), { title: 'けんたが予定を3件入れました', body: '5月4日(土) 水族館ほか' });
  assert.deepEqual(buildMessage('planAdded', v, { lang: 'en', hideContent: false }), { title: 'けんた added 3 plans', body: 'Sat, May 4 水族館 and more' });
  assert.deepEqual(buildMessage('planAdded', v, jaHidden), { title: 'けんたが予定を入れました', body: '' });
  assert.deepEqual(buildMessage('planAdded', { ...v, count: 1 }, ja), { title: 'けんたが予定を入れました', body: '5月4日(土) 水族館' });
});

test('相手と相手の名前', () => {
  assert.equal(partnerOf(['a', 'b'], 'a'), 'b');
  assert.equal(partnerOf(['a'], 'a'), null);
  assert.equal(partnerOf(undefined, 'a'), null);
  assert.equal(partnerName({ b: ' けんた ' }, 'b', 'ja'), 'けんた');
  assert.equal(partnerName({}, 'b', 'ja'), '相手');
  assert.equal(partnerName({}, 'b', 'en'), 'Your partner');
});

test('夜にためた通知は、種類ごとに 1 つにし、保存は件数を足す', () => {
  const merged = mergeQueued([
    { kind: 'placeSaved', vars: { partner: 'さき', place: 'カフェ', count: 1 }, route: 'place:p1', at: 1 },
    { kind: 'planAdded', vars: { partner: 'さき', plan: '水族館', date: '2024-05-04' }, route: 'plan:plan1', at: 2 },
    { kind: 'placeSaved', vars: { partner: 'さき', place: 'パン屋', count: 2 }, route: 'places', at: 3 },
  ]);
  assert.equal(merged.length, 2);
  assert.equal(merged[0].kind, 'placeSaved');
  assert.equal(merged[0].vars.count, 3);
  assert.equal(merged[0].vars.place, 'カフェ');
  assert.equal(merged[0].route, 'places');
});

test('夜にためた予定は件数を足し、最初の予定の日を開く', () => {
  const merged = mergeQueued([
    { kind: 'planAdded', vars: { partner: 'さき', plan: '水族館', date: '2024-05-04', count: 2 }, route: 'calendar:2024-05-04', at: 1 },
    { kind: 'planAdded', vars: { partner: 'さき', plan: '映画', date: '2024-05-11', count: 1 }, route: 'plan:plan2', at: 2 },
  ]);
  assert.equal(merged.length, 1);
  assert.equal(merged[0].vars.count, 3);
  assert.equal(merged[0].vars.plan, '水族館');
  assert.equal(merged[0].route, 'calendar:2024-05-04');
});


test('相手が加わったら作った人に、解除されたら解除されたほうに送る', () => {
  assert.deepEqual(pairTargets({ members: ['a'] }, { members: ['a', 'b'] }), [{ to: 'a', kind: 'partnerJoined' }]);
  assert.deepEqual(pairTargets({ members: ['a', 'b'] }, { members: ['a', 'b'], unpairedAt: new Date(), unpairedBy: 'b' }), [{ to: 'a', kind: 'unpaired' }]);
  // 名前を変えただけ・もう解除していた
  assert.deepEqual(pairTargets({ members: ['a', 'b'] }, { members: ['a', 'b'], names: { a: 'x' } }), []);
  assert.deepEqual(pairTargets({ members: ['a', 'b'], unpairedAt: 1, unpairedBy: 'a' }, { members: ['a', 'b'], unpairedAt: 1, unpairedBy: 'a' }), []);
});

test('質問: 先に答えたら相手に「答えました」、あとから答えたら先の人に「お互いの答え」', () => {
  assert.deepEqual(questionTargets(undefined, { a: '2024-05-01' }, ['a', 'b']), [{ to: 'b', kind: 'partnerAnswered' }]);
  assert.deepEqual(questionTargets({ a: '2024-05-01' }, { a: '2024-05-01', b: '2024-05-02' }, ['a', 'b']), [{ to: 'a', kind: 'revealed' }]);
  assert.deepEqual(questionTargets({ a: '2024-05-01' }, { a: '2024-05-01' }, ['a', 'b']), []);
});

test('作った人の相手に送る。ペアにいない人が作ったものは送らない', () => {
  assert.deepEqual(creationTarget('a', ['a', 'b'], 'planAdded'), { to: 'b', kind: 'planAdded' });
  assert.equal(creationTarget('x', ['a', 'b'], 'planAdded'), null);
  assert.equal(creationTarget('a', ['a'], 'planAdded'), null);
});

test('解除したペアには、解除と削除の予告のほかは送らない', () => {
  const unpaired = { members: ['a', 'b'], unpairedAt: new Date() };
  assert.equal(pairAllows(unpaired, 'placeSaved'), false);
  assert.equal(pairAllows(unpaired, 'unpaired'), true);
  assert.equal(pairAllows(unpaired, 'deletionSoon'), true);
  assert.equal(pairAllows({ members: ['a', 'b'] }, 'placeSaved'), true);
  assert.equal(pairAllows(undefined, 'placeSaved'), false);
});


test('今週末のイベントは、都道府県と数だけを書き、イベントの一覧を開く', () => {
  const vars = { partner: '', region: '東京都', regionEn: 'Tokyo', count: 3 };
  assert.deepEqual(buildMessage('weekendEvents', vars, { lang: 'ja', hideContent: true }), {
    title: '今週末のイベント',
    body: '東京都で、今週末に開いているイベントが3件あります。',
  });
  assert.equal(buildMessage('weekendEvents', { ...vars, count: 1 }, { lang: 'en', hideContent: false }).body, '1 event is open in Tokyo this weekend.');
  assert.equal(routeFor('weekendEvents', {}), 'events');
});
