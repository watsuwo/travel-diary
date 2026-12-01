// 週末の案の関数 (functions.ts の onCall の中身と、木曜の定期実行) を、Firestore のエミュレーターで確かめる。
// `cd firebase && npm run test:suggestion` で動かす (エミュレーターがないと動かないので、`npm test` の *.test.js には入れない)。
import { test, before } from 'node:test';
import assert from 'node:assert/strict';
import { initializeApp } from 'firebase-admin/app';
import { getFirestore, type Firestore } from 'firebase-admin/firestore';
import { accept, runWeekly, saveSettings, skip, stopSuggestions } from './functions.js';
import { RequestError, suggestionPlanId } from './requests.js';

// 2026-12-03 (木)。その週末は 12月5日(土)・6日(日)。
const TODAY = '2026-12-03';
const SAT = '2026-12-05';
const MUSEUM = { lat: 35.68, lng: 139.8 };

let db: Firestore;

before(async () => {
  const host = process.env.FIRESTORE_EMULATOR_HOST;
  assert.ok(host, 'エミュレーターの中で動かす (npm run test:suggestion)');
  // ほかのテストのファイルが置いたペアを、木曜の定期実行で拾わないように消す
  await fetch(`http://${host}/emulator/v1/projects/demo-odekake/databases/(default)/documents`, { method: 'DELETE' });
  initializeApp({ projectId: 'demo-odekake' });
  db = getFirestore();
  const batch = db.batch();
  batch.set(db.doc('stations/kiyosumi'), { name: '清澄白河', kana: 'きよすみしらかわ', regionId: 'tokyo', lat: 35.6823, lng: 139.7985 });
  const spot = (id: string, name: string, genre: string, dLat: number) =>
    batch.set(db.doc(`spots/${id}`), { regionId: 'tokyo', name, genre, lat: MUSEUM.lat + dLat, lng: MUSEUM.lng, isTrending: false, area: '清澄白河' });
  spot('s-museum', '汐見区立美術館', 'art', 0);
  spot('s-cafe', '珈琲 汐見', 'cafe', 0.003);
  spot('s-bakery', 'ベーカリー 小名木', 'food', -0.003);
  spot('s-gallery', 'ギャラリー 深川', 'art', 0.002);
  spot('s-tea', '茶房 木場', 'cafe', -0.002);
  batch.set(db.doc('events/e1'), {
    regionId: 'tokyo', status: 'published', title: '紙と光', genre: 'art', spotId: 's-museum', venueName: '汐見区立美術館',
    startsOn: '2026-10-01', endsOn: '2026-12-06', closedDates: [], priceYen: 1200, requiresReservation: false, ...MUSEUM, area: '清澄白河',
  });
  await batch.commit();
});

async function seedPair(id: string, o: { members?: string[]; weekend?: object } = {}) {
  await db.doc(`pairs/${id}`).set({
    members: o.members ?? [`${id}-a`, `${id}-b`],
    names: {},
    startedOn: '2024-04-01',
    ...(o.weekend ? { weekend: o.weekend } : {}),
  });
}

async function codeOf(p: Promise<unknown>): Promise<string> {
  try {
    await p;
  } catch (e) {
    return e instanceof RequestError ? e.code : String(e);
  }
  return 'ok';
}

test('はじめて設定を保存すると、その場で今週末の案を作る。好きな過ごし方は自分の分だけ変わる', async () => {
  await seedPair('p1');
  const first = await saveSettings(db, 'p1-a', { stationId: 'kiyosumi', genres: ['art', 'cafe'] }, TODAY);
  assert.equal(first.suggestion, 'created');
  const second = await saveSettings(db, 'p1-b', { stationId: 'kiyosumi', genres: ['food'] }, TODAY);
  assert.equal(second.suggestion, null, '2 回目からは作らない');

  const weekend = (await db.doc('pairs/p1').get()).get('weekend');
  assert.equal(weekend.active, true);
  assert.equal(weekend.stationName, '清澄白河');
  assert.equal(weekend.stationLat, 35.6823);
  assert.equal(weekend.stationLng, 139.7985);
  assert.deepEqual(weekend.genres, { 'p1-a': ['art', 'cafe'], 'p1-b': ['food'] });
  assert.equal((await db.doc(`pairs/p1/suggestions/${SAT}`).get()).get('status'), 'proposed');
});

test('相手が加わる前・ペアでない人・ない駅では保存できない', async () => {
  await seedPair('solo', { members: ['solo-a'] });
  assert.equal(await codeOf(saveSettings(db, 'solo-a', { stationId: 'kiyosumi', genres: [] }, TODAY)), 'failed-precondition');
  assert.equal(await codeOf(saveSettings(db, 'stranger', { stationId: 'kiyosumi', genres: [] }, TODAY)), 'failed-precondition');
  assert.equal(await codeOf(saveSettings(db, 'p1-a', { stationId: 'nowhere', genres: [] }, TODAY)), 'not-found');
});

test('この案で行くと、案の日にふたりの予定ができる。二重に押しても 1 つ', async () => {
  const [a, b] = await Promise.all([accept(db, 'p1-b', { weekId: SAT }, TODAY), accept(db, 'p1-a', { weekId: SAT }, TODAY)]);
  assert.equal(a.planId, suggestionPlanId('p1', SAT));
  assert.equal(b.planId, a.planId);
  const plans = await db.collection('pairs/p1/plans').get();
  assert.equal(plans.size, 1);
  const plan = plans.docs[0].data();
  const suggestion = (await db.doc(`pairs/p1/suggestions/${SAT}`).get()).data()!;
  assert.equal(plan.title, suggestion.title);
  assert.equal(plan.date, suggestion.date);
  assert.ok(['p1-a', 'p1-b'].includes(plan.createdBy));
  assert.equal(plan.stops.length, suggestion.stops.length);
  assert.equal(typeof plan.lat, 'number');
  assert.equal(suggestion.status, 'accepted');

  // 決めたあとは、別の案にできない
  assert.equal((await skip(db, 'p1-a', { weekId: SAT, reason: null }, TODAY)).result, 'existing');
  // 先週の案・ほかのペアの案は決められない
  assert.equal(await codeOf(accept(db, 'p1-a', { weekId: '2026-11-28' }, TODAY)), 'failed-precondition');
  await seedPair('p2');
  assert.equal(await codeOf(accept(db, 'p2-a', { weekId: SAT }, TODAY)), 'not-found');
});

test('ふたりが同時に別の案を押しても、1 回分だけ進む', async () => {
  await seedPair('p3');
  await saveSettings(db, 'p3-a', { stationId: 'kiyosumi', genres: ['art', 'cafe'] }, TODAY);
  const before = (await db.doc(`pairs/p3/suggestions/${SAT}`).get()).data()!;
  const results = await Promise.all([
    skip(db, 'p3-a', { weekId: SAT, reason: 'notInMood' }, TODAY),
    skip(db, 'p3-b', { weekId: SAT, reason: null }, TODAY),
  ]);
  const after = (await db.doc(`pairs/p3/suggestions/${SAT}`).get()).data()!;
  if (results.some((r) => r.result === 'created')) {
    assert.equal(after.skipCount, before.skipCount + 1, JSON.stringify(results));
  } else {
    assert.equal(after.skipCount, before.skipCount);
  }
});

test('木曜の定期実行は、使っているペアにだけ案を作って、ふたりに知らせる。止めたペア・もう案があるペアには送らない', async () => {
  await seedPair('p4', { weekend: { active: true, stationId: 'kiyosumi', genres: {} } });
  await seedPair('p5', { weekend: { active: true, stationId: 'kiyosumi', genres: {} } });
  await stopSuggestions(db, 'p5-a');
  await db.doc('users/p4-b').set({ notifications: { categories: { weekendIdea: false } } });

  const sent: string[] = [];
  const tally = await runWeekly(db, TODAY, async (uid, kind, vars) => {
    assert.equal(kind, 'weekendIdea');
    assert.equal(vars.date, (await db.doc(`pairs/p4/suggestions/${SAT}`).get()).get('date'));
    sent.push(uid);
  });
  assert.deepEqual(sent, ['p4-a'], '設定で切った人には送らない');
  assert.equal(tally.created, 1);
  assert.ok((await db.doc(`pairs/p5/suggestions/${SAT}`).get()).exists === false, '止めたペアには作らない');
  // p1・p3 (設定したときに作った) は existing で、知らせない
  assert.equal(tally.existing, 2);
});
