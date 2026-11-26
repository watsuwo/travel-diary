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
  matchedTarget,
  pairTargets,
  questionTargets,
  creationTarget,
  pairAllows,
  proposalDeclinedTarget,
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
  assert.equal(wants('matched', allOff), false);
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
  assert.deepEqual(buildMessage('matched', v, ja).body, '海辺のカフェ。行く日を決めますか？');
  for (const k of ['placeSaved', 'matched', 'planAdded', 'memoryAdded', 'proposalReceived', 'proposalDeclined', 'planTomorrow', 'makeMemory', 'specialDaySoon', 'specialDay', 'onThisDay'] as NotificationKind[]) {
    const m = buildMessage(k, { ...v, label: 'けんたの誕生日', days: 7 }, jaHidden);
    const text = m.title + m.body;
    for (const secret of ['海辺のカフェ', '水族館', 'けんたの誕生日']) {
      assert.equal(text.includes(secret), false, `${k} に ${secret} が出ている: ${text}`);
    }
  }
});

test('まとめた保存は件数を出す', () => {
  assert.deepEqual(buildMessage('placeSaved', { partner: 'さき', place: '海辺のカフェ', count: 3 }, ja), {
    title: 'さきが行きたい場所を3件保存しました',
    body: '海辺のカフェほか',
  });
  assert.equal(buildMessage('placeSaved', { partner: 'Saki', place: 'Cafe', count: 3 }, { lang: 'en', hideContent: false }).title, 'Saki saved 3 places');
});

test('文面に「さん」と「マッチ」を使わない (docs/glossary.md)', () => {
  const kinds: NotificationKind[] = ['partnerJoined', 'placeSaved', 'matched', 'planAdded', 'memoryAdded', 'proposalReceived', 'proposalDeclined', 'partnerAnswered', 'revealed', 'unpaired', 'planTomorrow', 'makeMemory', 'specialDaySoon', 'specialDay', 'onThisDay', 'deletionSoon'];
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
  assert.equal(routeFor('placeSaved', { placeId: 'p1', count: 2 }), 'places');
  assert.equal(routeFor('planAdded', { date: '2024-05-04' }), 'calendar:2024-05-04');
  assert.equal(routeFor('makeMemory', { planId: 'plan1' }), 'makeMemory:plan1');
  assert.equal(routeFor('unpaired', {}), 'home');
});

test('30 分のあいだの保存はまとめ、過ぎたら数え直す', () => {
  const a = coalesce(undefined, 'カフェ', 0);
  const b = coalesce(a, 'パン屋', COALESCE_MS - 1);
  assert.deepEqual(b, { since: 0, count: 2, firstPlace: 'カフェ' });
  assert.deepEqual(coalesce(b, '水族館', COALESCE_MS), { since: COALESCE_MS, count: 1, firstPlace: '水族館' });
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
    { kind: 'planAdded', vars: { partner: 'さき', plan: '水族館', date: '2024-05-04' }, route: 'calendar:2024-05-04', at: 2 },
    { kind: 'placeSaved', vars: { partner: 'さき', place: 'パン屋', count: 2 }, route: 'places', at: 3 },
  ]);
  assert.equal(merged.length, 2);
  assert.equal(merged[0].kind, 'placeSaved');
  assert.equal(merged[0].vars.count, 3);
  assert.equal(merged[0].vars.place, 'カフェ');
  assert.equal(merged[0].route, 'places');
});

test('ハートで、ふたりとも行きたい場所になったら、先に付けていた人に送る', () => {
  assert.deepEqual(matchedTarget(['a'], ['a', 'b'], ['a', 'b']), { to: 'a', kind: 'matched' });
  // もうふたりとも付けていた・まだひとりだけ・外した
  assert.equal(matchedTarget(['a', 'b'], ['a', 'b'], ['a', 'b']), null);
  assert.equal(matchedTarget([], ['b'], ['a', 'b']), null);
  assert.equal(matchedTarget(['a', 'b'], ['a'], ['a', 'b']), null);
  // 相手がまだいない
  assert.equal(matchedTarget([], ['a'], ['a']), null);
});

test('相手が加わったら作った人に、解除されたら解除されたほうに送る', () => {
  assert.deepEqual(pairTargets({ members: ['a'] }, { members: ['a', 'b'] }), [{ to: 'a', kind: 'partnerJoined' }]);
  assert.deepEqual(pairTargets({ members: ['a', 'b'] }, { members: ['a', 'b'], unpairedAt: new Date(), unpairedBy: 'b' }), [{ to: 'a', kind: 'unpaired' }]);
  // 名前を変えただけ・もう解除していた
  assert.deepEqual(pairTargets({ members: ['a', 'b'] }, { members: ['a', 'b'], names: { a: 'x' } }), []);
  assert.deepEqual(pairTargets({ members: ['a', 'b'], unpairedAt: 1, unpairedBy: 'a' }, { members: ['a', 'b'], unpairedAt: 1, unpairedBy: 'a' }), []);
});

test('質問: 先に答えたら相手に「答えました」、あとから答えたら先の人に「答え合わせ」', () => {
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

test('この日どう？: 届いた文は最初の日に「ほか」を付け、断られたら提案した人に送る', () => {
  assert.deepEqual(
    buildMessage('proposalReceived', { partner: 'さき', place: '海辺のカフェ', date: '2024-05-04', count: 2 }, ja),
    { title: 'さきから「この日どう？」が届きました', body: '海辺のカフェ・5月4日(土)ほか' },
  );
  assert.equal(buildMessage('proposalReceived', { partner: 'さき', place: '海辺のカフェ', date: '2024-05-04', count: 1 }, ja).body, '海辺のカフェ・5月4日(土)');
  assert.deepEqual(proposalDeclinedTarget({ createdBy: 'a' }, { createdBy: 'a', declinedAt: '2024-05-01T10:00:00' }, ['a', 'b']), { to: 'a', kind: 'proposalDeclined' });
  // もう断っていた・断っていない・ペアにいない人の提案
  assert.equal(proposalDeclinedTarget({ createdBy: 'a', declinedAt: 'x' }, { createdBy: 'a', declinedAt: 'x' }, ['a', 'b']), null);
  assert.equal(proposalDeclinedTarget({ createdBy: 'a' }, { createdBy: 'a' }, ['a', 'b']), null);
  assert.equal(proposalDeclinedTarget({ createdBy: 'x' }, { createdBy: 'x', declinedAt: 'y' }, ['a', 'b']), null);
});
