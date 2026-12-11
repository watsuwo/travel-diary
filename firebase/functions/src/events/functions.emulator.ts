// イベントの一覧の定期実行と、木曜の知らせ (functions.ts) を、Firestore のエミュレーターで確かめる。
// `cd firebase && npm run test:emulator` で動かす (エミュレーターがないと動かないので、`npm test` の *.test.js には入れない)。
import { test, before } from 'node:test';
import assert from 'node:assert/strict';
import { initializeApp, getApps } from 'firebase-admin/app';
import { getFirestore, type Firestore } from 'firebase-admin/firestore';
import { rebuildFeeds, runWeekendNotice } from './functions.js';

// 2026-12-10 (木) 20 時 (東京)。その週末は 12月12日(土)・13日(日)
const NOW = new Date('2026-12-10T11:00:00Z');
let db: Firestore;

before(async () => {
  const host = process.env.FIRESTORE_EMULATOR_HOST;
  assert.ok(host, 'エミュレーターの中で動かす (npm run test:emulator)');
  // ほかのテストのファイルが置いたペアやイベントを拾わないように消す
  await fetch(`http://${host}/emulator/v1/projects/demo-odekake/databases/(default)/documents`, { method: 'DELETE' });
  if (getApps().length === 0) initializeApp({ projectId: 'demo-odekake' });
  db = getFirestore();
  const batch = db.batch();
  batch.set(db.doc('eventSources/src1'), { regionId: 'tokyo', lastSuccessAt: '2026-12-09T18:17:00Z' });
  const event = (id: string, o: object) =>
    batch.set(db.doc(`events/${id}`), {
      regionId: 'tokyo', status: 'published', title: id, genre: 'art', venueName: '汐見区立美術館', area: '江東区',
      startsOn: '2026-11-01', endsOn: '2026-12-21', closedDates: [], sourceId: 'src1', lastSeenAt: '2026-12-09T18:17:00Z',
      sourceUrl: 'https://museum.example/a', extracted: { title: { evidence: '原文' } }, ...o,
    });
  event('open', {});
  event('pending', { status: 'pending' });
  event('cancelled', { cancelledAt: '2026-12-08T00:00:00Z' });
  event('gone', { lastSeenAt: '2026-12-01T18:17:00Z' });
  event('ended', { endsOn: '2026-12-09' });
  event('osaka', { regionId: 'osaka' });
  await batch.commit();
});

test('出してよいイベントの、出してよい項目だけを都道府県の一覧に写す。変わらなければ書かない', async () => {
  assert.deepEqual(await rebuildFeeds(db, NOW), { tokyo: 1 });
  const feed = (await db.doc('eventFeeds/tokyo').get()).data()!;
  assert.equal(feed.name, '東京都');
  assert.deepEqual(feed.events.map((e: { id: string }) => e.id), ['open']);
  assert.equal(feed.events[0].extracted, undefined, '取り出しの原文は写さない');
  assert.equal(feed.events[0].addedOn, null, 'はじめて作った一覧は新着にしない');
  const updatedAt = feed.updatedAt;

  await rebuildFeeds(db, NOW);
  assert.ok((await db.doc('eventFeeds/tokyo').get()).get('updatedAt').isEqual(updatedAt), '同じ中身なら書かない');

  await db.doc('events/new').set({ regionId: 'tokyo', status: 'published', title: 'new', startsOn: '2026-12-12', endsOn: '2026-12-12', closedDates: [] });
  await rebuildFeeds(db, NOW);
  const events = (await db.doc('eventFeeds/tokyo').get()).get('events') as { id: string; addedOn: string | null }[];
  // 始まりが近い順 (open は始まっているので今日として数える)
  assert.deepEqual(events.map((e) => [e.id, e.addedOn]), [['open', null], ['new', '2026-12-10']]);
});

test('木曜の知らせは、都道府県を選んだペアの人に、今週末に開いている数を送る。解除したペアと、切った人には送らない', async () => {
  const batch = db.batch();
  batch.set(db.doc('pairs/p1'), { members: ['a', 'b'], eventRegion: 'tokyo' });
  batch.set(db.doc('pairs/p2'), { members: ['c'], eventRegion: 'tokyo' });
  batch.set(db.doc('pairs/p3'), { members: ['d', 'e'], eventRegion: 'tokyo', unpairedAt: new Date() });
  batch.set(db.doc('pairs/p4'), { members: ['f', 'g'] });
  batch.set(db.doc('users/b'), { notifications: { categories: { weekendEvents: false } } });
  await batch.commit();
  const sent: [string, number | undefined, string][] = [];
  const tally = await runWeekendNotice(db, NOW, async (uid, _kind, vars, route) => {
    sent.push([uid, vars.count, route]);
  });
  assert.deepEqual(tally, { tokyo: 2 });
  assert.deepEqual(sent.sort(), [['a', 2, 'events'], ['c', 2, 'events']]);
});

test('今週末に開いているイベントがなければ送らない', async () => {
  await db.doc('eventFeeds/tokyo').update({ events: [] });
  const sent: string[] = [];
  await runWeekendNotice(db, NOW, async (uid) => {
    sent.push(uid);
  });
  assert.deepEqual(sent, []);
});
