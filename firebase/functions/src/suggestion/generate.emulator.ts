// 段階 0 の確認: Firestore のエミュレーターで、ペアの今週末の案を 1 つ作れるか。
// `cd firebase && npm run test:suggestion` で動かす (エミュレーターがないと動かないので、`npm test` の *.test.js には入れない)。
import { test, before } from 'node:test';
import assert from 'node:assert/strict';
import { initializeApp } from 'firebase-admin/app';
import { getFirestore, Timestamp, type Firestore } from 'firebase-admin/firestore';
import { generateSuggestion, loadMaterials, sharedMaterials } from './generate.js';

// 2026-12-03 (木)。その週末は 12月5日(土)・6日(日)。
const TODAY = '2026-12-03';
const SAT = '2026-12-05';
const SUN = '2026-12-06';
const MUSEUM = { lat: 35.68, lng: 139.8 };
/** 材料が多いときの読み込みの時間を見るための、ほかの店とイベントの数。 */
const FILLER = 500;

let db: Firestore;

before(async () => {
  assert.ok(process.env.FIRESTORE_EMULATOR_HOST, 'エミュレーターの中で動かす (npm run test:suggestion)');
  initializeApp({ projectId: 'demo-odekake' });
  db = getFirestore();
  const batch = db.batch();
  batch.set(db.doc('stations/kiyosumi'), { name: '清澄白河', regionId: 'tokyo', lat: 35.6823, lng: 139.7985 });
  batch.set(db.doc('spots/s-museum'), { regionId: 'tokyo', name: '汐見区立美術館', genre: 'art', ...MUSEUM, isTrending: false, area: '清澄白河' });
  batch.set(db.doc('spots/s-cafe'), { regionId: 'tokyo', name: '珈琲 汐見', genre: 'cafe', lat: MUSEUM.lat + 0.003, lng: MUSEUM.lng, isTrending: false, area: '清澄白河' });
  batch.set(db.doc('spots/s-bakery'), { regionId: 'tokyo', name: 'ベーカリー 小名木', genre: 'food', lat: MUSEUM.lat - 0.003, lng: MUSEUM.lng, isTrending: false, area: '清澄白河' });
  batch.set(db.doc('events/e1'), {
    regionId: 'tokyo', status: 'published', title: '紙と光', genre: 'art', spotId: 's-museum', venueName: '汐見区立美術館',
    startsOn: '2026-10-01', endsOn: SUN, closedDates: [], priceYen: 1200, requiresReservation: false, ...MUSEUM, area: '清澄白河',
  });
  // 運営が確かめる前のイベントは使わない
  batch.set(db.doc('events/e-draft'), {
    regionId: 'tokyo', status: 'pending', title: '確かめる前', genre: 'art', spotId: null, venueName: '', startsOn: '2026-10-01', endsOn: SUN, closedDates: [], priceYen: null, ...MUSEUM,
  });
  await batch.commit();

  // 遠くの店とイベントを足す (15km より外なので材料にならないが、読み込みには入る)
  for (let i = 0; i < FILLER; i += 250) {
    const b = db.batch();
    for (let j = i; j < Math.min(i + 250, FILLER); j++) {
      b.set(db.doc(`spots/far-${j}`), { regionId: 'tokyo', name: `遠くの店 ${j}`, genre: 'cafe', lat: 35.9, lng: 139.3, isTrending: true });
      b.set(db.doc(`events/far-${j}`), { regionId: 'tokyo', status: 'published', title: `遠くのイベント ${j}`, genre: 'art', spotId: null, venueName: '', startsOn: SAT, endsOn: SUN, closedDates: [], priceYen: null, lat: 35.9, lng: 139.3 });
    }
    await b.commit();
  }
});

const saved = Timestamp.fromDate(new Date('2026-11-01T00:00:00.000Z'));

async function seedPair(id: string, o: { busyA?: string[]; planOn?: string; weekend?: boolean } = {}) {
  const pair = db.doc(`pairs/${id}`);
  await pair.set({
    members: ['a', 'b'],
    names: { a: 'さき', b: 'けんた' },
    startedOn: '2024-04-01',
    ...(o.weekend === false ? {} : { weekend: { stationId: 'kiyosumi', genres: { a: ['art', 'cafe'], b: ['art'] } } }),
  });
  await pair.collection('busy').doc('a').set({ days: o.busyA ?? [] });
  await pair.collection('places').doc('p-ramen').set({
    name: 'らーめん一番', tag: 'food', addedBy: 'b', createdAt: saved, updatedAt: saved, lat: MUSEUM.lat + 0.004, lng: MUSEUM.lng,
  });
  await pair.collection('places').doc('p-trip').set({ name: '白浜', tag: 'trip', addedBy: 'a', createdAt: saved, updatedAt: saved, lat: 33.68, lng: 135.34 });
  if (o.planOn) await pair.collection('plans').doc('plan1').set({ title: '水族館', date: o.planOn, createdBy: 'a', createdAt: saved, updatedAt: saved, placeIds: [] });
}

test('ふたりの空いている日 (日曜) に、イベントを主役にした案を作って保存する', async () => {
  await seedPair('pair1', { busyA: [SAT] });
  const started = performance.now();
  const result = await generateSuggestion(db, { pairId: 'pair1', today: TODAY });
  const ms = Math.round(performance.now() - started);
  console.log(`1 案を作るのにかかった時間: ${ms}ms (材料の読み込み: 店 ${FILLER + 3}・イベント ${FILLER + 2})`);

  assert.equal(result.kind, 'created');
  if (result.kind !== 'created') return;
  assert.equal(result.id, SAT);
  assert.equal(result.doc.date, SUN);
  const main = result.doc.stops.find((s) => s.isMain)!;
  assert.equal(main.eventId, 'e1');
  assert.ok(result.doc.stops.some((s) => s.placeId === 'p-ramen'), '近くの行きたい場所を添える');
  assert.ok(!result.doc.stops.some((s) => s.placeId === 'p-trip'), '旅行のタグは使わない');
  assert.ok(result.doc.reasons.includes('会期が今週末まで'));

  const saved = (await db.doc(`pairs/pair1/suggestions/${SAT}`).get()).data()!;
  assert.equal(saved.title, result.doc.title);
  assert.equal(saved.status, 'proposed');
  console.log('作った案:', JSON.stringify({ title: saved.title, reasons: saved.reasons, date: saved.date, stops: saved.stops.map((s: { startsAt: string; name: string }) => `${s.startsAt} ${s.name}`) }));
});

test('もう一度呼んでも増やさない。別の案では同じ場所を出さず、出せなければ今の案を残す', async () => {
  const again = await generateSuggestion(db, { pairId: 'pair1', today: TODAY });
  assert.equal(again.kind, 'existing');

  const skipped = await generateSuggestion(db, { pairId: 'pair1', today: TODAY, skip: { reason: 'notInMood' } });
  if (skipped.kind === 'created') {
    assert.ok(!skipped.doc.stops.some((s) => s.eventId === 'e1'), '見送った主役は出さない');
    assert.equal(skipped.doc.skipCount, 1);
  } else {
    assert.equal(skipped.kind, 'noCandidates');
    const kept = (await db.doc(`pairs/pair1/suggestions/${SAT}`).get()).data()!;
    assert.equal(kept.stops.find((s: { isMain: boolean }) => s.isMain).eventId, 'e1');
  }
});

test('週末にふたりの予定がある・設定していないペアには作らない', async () => {
  await seedPair('pair2', { planOn: SAT });
  assert.equal((await generateSuggestion(db, { pairId: 'pair2', today: TODAY })).kind, 'noFreeDay');
  await seedPair('pair3', { weekend: false });
  assert.equal((await generateSuggestion(db, { pairId: 'pair3', today: TODAY })).kind, 'notSetUp');
});

test('地域の材料は、その週末より前に終わったイベントを読まない。木曜の定期実行では、同じ地域を 1 回だけ読む', async () => {
  await db.doc('events/e-ended').set({
    regionId: 'tokyo', status: 'published', title: '終わった展示', genre: 'art', spotId: null, venueName: '',
    startsOn: '2026-09-01', endsOn: '2026-11-30', closedDates: [], priceYen: null, ...MUSEUM,
  });
  const m = await loadMaterials(db, 'tokyo', SAT);
  const ids = m.events.map((d) => d.id);
  assert.ok(ids.includes('e1'));
  assert.ok(!ids.includes('e-ended'));
  assert.ok(!ids.includes('e-draft'));
  const load = sharedMaterials(db);
  assert.equal(load('tokyo', SAT), load('tokyo', SAT));
  assert.notEqual(load('tokyo', SAT), load('osaka', SAT));
});
