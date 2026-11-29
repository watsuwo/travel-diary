// 収集の置き場所 (src/db.ts) と毎日の巡回を、Firestore のエミュレーターで確かめる。
// `cd crawler && npm run test:emulator` で動かす (エミュレーターがないと動かないので、npm test には入れない)。
import { before, test } from 'node:test';
import assert from 'node:assert/strict';
import { initializeApp } from 'firebase-admin/app';
import { getFirestore, type Firestore } from 'firebase-admin/firestore';
import { runDaily } from '../src/daily.ts';
import { EventStore } from '../src/db.ts';
import type { EventExtractor } from '../src/extract.ts';
import type { PoliteFetcher } from '../src/fetcher.ts';
import { importStations } from '../src/import-stations.ts';
import { seedSources, sourceId, spotId } from '../src/seed-sources.ts';

let db: Firestore;
let store: EventStore;
const TODAY = '2026-11-26';
const URL_ = 'https://museum.example/exhibitions/';

before(async () => {
  const host = process.env['FIRESTORE_EMULATOR_HOST'];
  assert.ok(host, 'エミュレーターの中で動かす (npm run test:emulator)');
  await fetch(`http://${host}/emulator/v1/projects/demo-odekake/databases/(default)/documents`, { method: 'DELETE' });
  initializeApp({ projectId: 'demo-odekake' });
  db = getFirestore();
  store = new EventStore(db);
});

// 本文 (見える文字) の変化で取り直すかを決めるので、会期も本文に書く (実際のページと同じ)
const page = (events: { name: string; startDate: string; endDate: string }[]) =>
  `<html><body><h1>展覧会</h1>${events.map((e) => `<p>${e.name} ${e.startDate}〜${e.endDate}</p>`).join('')}` +
  `<script type="application/ld+json">${JSON.stringify(events.map((e) => ({ '@type': 'ExhibitionEvent', ...e })))}</script></body></html>`;

function deps(html: () => string, extracted: { calls: number }) {
  const fetcher = {
    fetch: async (url: string) => ({ url, status: 200, html: html() }),
    close: async () => {},
  } as unknown as PoliteFetcher;
  const extractor = {
    extract: async () => {
      extracted.calls++;
      return [];
    },
  } as unknown as EventExtractor;
  return { store, fetcher, extractor, today: TODAY };
}

test('巡回先を登録すると施設もでき、何度流しても重ならない。動かすのは人が有効にしてから', async () => {
  const entry = {
    name: '汐見区立美術館', genre: 'art' as const, url: URL_, area: '江東区', lat: 35.68, lng: 139.8,
    needs_browser: false, robots_ok: true, reachable: true,
  };
  const blocked = { ...entry, name: '止められた館', url: 'https://blocked.example/', robots_ok: false };
  const scripted = { ...entry, name: 'ブラウザが要る館', url: 'https://scripted.example/', needs_browser: true };
  assert.deepEqual(await seedSources(db, 'tokyo', [entry, blocked, scripted]), { added: 1, skipped: ['止められた館', 'ブラウザが要る館'] });
  await seedSources(db, 'tokyo', [entry]);
  assert.equal((await db.collection('spots').get()).size, 1);
  assert.equal((await db.collection('eventSources').get()).size, 1);
  assert.deepEqual(await store.activeSources(), [], 'まだ有効にしていない');

  await db.doc(`eventSources/${sourceId(URL_)}`).update({ isActive: true, termsCheckedOn: TODAY });
  const [source] = await store.activeSources();
  assert.equal(source?.spot?.id, spotId('tokyo', '汐見区立美術館'));
  assert.deepEqual(source?.spot?.location, { lat: 35.68, lng: 139.8 });
});

test('毎日の巡回: JSON-LD のイベントを、案を作る関数が読む形で確認待ちとして書く。本文が同じなら取り直さない', async () => {
  let html = page([{ name: '紙と光', startDate: '2026-11-01', endDate: '2026-12-06', offers: { price: '1200' } } as never]);
  const extracted = { calls: 0 };
  const first = await runDaily(deps(() => html, extracted), '2026-11-26T18:17:00Z');
  assert.equal(first.stats.events_extracted, 1, JSON.stringify(first.stats));
  assert.equal(extracted.calls, 0, 'JSON-LD があれば AI を呼ばない');

  const events = await db.collection('events').get();
  assert.equal(events.size, 1);
  const e = events.docs[0]!.data();
  assert.equal(e['status'], 'pending', '運営が確かめるまで案に使わない');
  assert.equal(e['regionId'], 'tokyo');
  assert.equal(e['title'], '紙と光');
  assert.equal(e['genre'], 'art');
  assert.deepEqual([e['startsOn'], e['endsOn'], e['priceYen']], ['2026-11-01', '2026-12-06', 1200]);
  assert.deepEqual([e['lat'], e['lng'], e['area'], e['venueName']], [35.68, 139.8, '江東区', '汐見区立美術館']);
  assert.equal(e['spotId'], spotId('tokyo', '汐見区立美術館'));
  assert.equal(e['cancelledAt'], null);
  const source = (await db.doc(`eventSources/${sourceId(URL_)}`).get()).data()!;
  assert.equal(source['lastEventCount'], 1);
  assert.equal(source['lastSuccessAt'], '2026-11-26T18:17:00Z');

  // 本文が同じ: 見つかった時刻だけ進める
  const second = await runDaily(deps(() => html, extracted), '2026-11-27T18:17:00Z');
  assert.equal(second.stats.pages_changed, 0);
  assert.equal((await events.docs[0]!.ref.get()).get('lastSeenAt'), '2026-11-27T18:17:00Z');

  // 運営が公開したあとに会期が変わったら、確認待ちに戻す
  await events.docs[0]!.ref.update({ status: 'published', reviewedAt: '2026-11-27T01:00:00Z' });
  html = page([{ name: '紙と光', startDate: '2026-11-01', endDate: '2026-12-13' }]);
  const third = await runDaily(deps(() => html, extracted), '2026-11-28T18:17:00Z');
  assert.deepEqual(third.stats.errors, []);
  const after = (await events.docs[0]!.ref.get()).data()!;
  assert.equal(after['endsOn'], '2026-12-13');
  assert.equal(after['status'], 'pending');
  assert.equal((await db.collection('events').get()).size, 1, '同じイベントは 1 つのまま');
});

test('別の巡回先に同じイベント (タイトル・会場・会期が同じ) があれば足さない', async () => {
  const [event] = (await db.collection('events').get()).docs;
  assert.equal(await store.insertEvent({ dedupe_key: event!.get('dedupeKey'), page_id: 'other', title: 'x' }), false);
  assert.equal(await store.insertEvent({ dedupe_key: 'new-key', title: 'y' }), true);
});

test('当日の取り直しは、ペアが決めた週末の案に入っているイベントだけを選ぶ', async () => {
  const [event] = (await db.collection('events').where('title', '==', '紙と光').get()).docs;
  await db.doc('pairs/p1/suggestions/2026-11-28').set({
    date: '2026-11-29', status: 'accepted', stops: [{ name: '珈琲', eventId: null }, { name: '紙と光', eventId: event!.id }],
  });
  await db.doc('pairs/p2/suggestions/2026-11-28').set({ date: '2026-11-29', status: 'proposed', stops: [{ eventId: 'zzz' }] });
  const found = await store.eventsInConfirmedPlans('2026-11-29');
  assert.deepEqual(found.map((e) => e.title), ['紙と光']);
  assert.equal(found[0]!.page?.url, URL_);
  assert.equal(found[0]!.source?.spot?.name, '汐見区立美術館');
  assert.deepEqual(await store.eventsInConfirmedPlans('2026-11-30'), []);
});

test('駅を書く (同じ ID は上書き)', async () => {
  await importStations(db, 'tokyo', [{ id: 'kiyosumi', name: '清澄白河', kana: 'きよすみしらかわ', lat: 35.68, lng: 139.79 }]);
  await importStations(db, 'tokyo', [{ id: 'kiyosumi', name: '清澄白河', kana: 'きよすみしらかわ', lat: 35.6823, lng: 139.7988 }]);
  assert.deepEqual((await db.doc('stations/kiyosumi').get()).data(), {
    name: '清澄白河', kana: 'きよすみしらかわ', regionId: 'tokyo', lat: 35.6823, lng: 139.7988,
  });
});
