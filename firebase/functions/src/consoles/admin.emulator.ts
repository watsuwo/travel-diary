// 管理画面の関数 (admin.ts の runAdminAction) を、Firestore のエミュレーターで確かめる。
// `cd firebase && npm run test:emulator` で、ほかのエミュレーターのテストといっしょに動かす。
import { test, before } from 'node:test';
import assert from 'node:assert/strict';
import { initializeApp, getApps } from 'firebase-admin/app';
import { getFirestore, Timestamp, type Firestore } from 'firebase-admin/firestore';
import { AdminError, runAdminAction, type Context } from './admin.js';

// 2026-12-03 (木)。次の週末は 12月5日(土)・6日(日)。
const ctx: Context = { email: 'ops@example.com', today: '2026-12-03', now: new Date('2026-12-03T03:00:00Z') };
let db: Firestore;
const run = (data: unknown) => runAdminAction(db, data, ctx);

before(async () => {
  const host = process.env.FIRESTORE_EMULATOR_HOST;
  assert.ok(host, 'エミュレーターの中で動かす');
  // ほかのテストのファイルが置いた案やイベントを数えないように消す
  await fetch(`http://${host}/emulator/v1/projects/demo-odekake/databases/(default)/documents`, { method: 'DELETE' });
  if (getApps().length === 0) initializeApp({ projectId: 'demo-odekake' });
  db = getFirestore();
  const batch = db.batch();
  batch.set(db.doc('eventSources/adm-src'), { regionId: 'tokyo', name: '汐見区立美術館', url: 'https://museum.example/', isActive: false, termsCheckedOn: null, autoPublish: false, consecutiveFailures: 0 });
  const event = (id: string, o: object) =>
    batch.set(db.doc(`events/${id}`), { regionId: 'tokyo', title: id, genre: 'art', venueName: '汐見区立美術館', sourceId: 'adm-src', sourceUrl: 'https://museum.example/a', closedDates: [], ...o });
  event('adm-weekend', { status: 'pending', startsOn: '2026-11-01', endsOn: '2026-12-06', extracted: { title: { value: 'x', evidence: 'x' } } });
  event('adm-later', { status: 'pending', startsOn: '2026-12-20', endsOn: '2027-01-10' });
  event('adm-ended', { status: 'pending', startsOn: '2026-10-01', endsOn: '2026-11-30' });
  event('adm-published', { status: 'published', startsOn: '2026-11-01', endsOn: '2026-12-31' });
  await batch.commit();
});

test('確認待ちは、終わっていないものだけ、次の週末に開くものが先', async () => {
  const rows = (await run({ action: 'reviewQueue' })) as { id: string; isThisWeekend: boolean; sourceName: string }[];
  const mine = rows.filter((r) => r.id.startsWith('adm-'));
  assert.deepEqual(mine.map((r) => [r.id, r.isThisWeekend]), [['adm-weekend', true], ['adm-later', false]]);
  assert.equal(mine[0]!.sourceName, '汐見区立美術館');
});

test('探す・詳細を見る', async () => {
  const found = (await run({ action: 'events', status: 'published', query: 'ADM-PUB' })) as { events: { id: string }[]; next: unknown };
  assert.deepEqual(found.events.map((e) => e.id), ['adm-published']);
  assert.equal(found.next, null);
  const detail = (await run({ action: 'event', id: 'adm-weekend' })) as Record<string, unknown>;
  assert.deepEqual(detail.source, { id: 'adm-src', name: '汐見区立美術館', url: 'https://museum.example/' });
  assert.ok(detail.extracted, '取り出しの結果 (根拠の原文) も返す');
  await assert.rejects(run({ action: 'event', id: 'nope' }), (e: AdminError) => e.code === 'not-found');
  await assert.rejects(run({ action: 'event', id: '../users/x' }), (e: AdminError) => e.code === 'invalid-argument');
});

test('直して公開すると確認の時刻が付き、確認待ちに戻すと消える。終わりが始まりより前は断る', async () => {
  await run({ action: 'reviewEvent', id: 'adm-weekend', status: 'published', changes: { title: '紙と光', closedDates: ['2026-12-01'] } });
  let e = (await db.doc('events/adm-weekend').get()).data()!;
  assert.deepEqual([e.status, e.title, e.closedDates, e.reviewedAt], ['published', '紙と光', ['2026-12-01'], ctx.now.toISOString()]);
  await run({ action: 'reviewEvent', id: 'adm-weekend', status: 'pending' });
  e = (await db.doc('events/adm-weekend').get()).data()!;
  assert.deepEqual([e.status, e.reviewedAt], ['pending', null]);
  await assert.rejects(run({ action: 'reviewEvent', id: 'adm-weekend', status: 'published', changes: { endsOn: '2026-10-01' } }), AdminError);
  await assert.rejects(run({ action: 'reviewEvent', id: 'adm-weekend', status: 'deleted' }), AdminError);
});

test('巡回先は、規約を確かめた日がないと始められない。消すと止まる', async () => {
  await assert.rejects(run({ action: 'setSourceActive', id: 'adm-src', active: true }), (e: AdminError) => e.code === 'failed-precondition');
  const base = { action: 'saveSource', id: 'adm-src', name: '汐見区立美術館', url: 'https://museum.example/', autoPublish: false };
  await run({ ...base, termsCheckedOn: '2026-12-02' });
  await run({ action: 'setSourceActive', id: 'adm-src', active: true });
  assert.equal((await db.doc('eventSources/adm-src').get()).get('isActive'), true);
  const [row] = ((await run({ action: 'sources' })) as { id: string; upcomingEvents: number; pendingEvents: number }[]).filter((s) => s.id === 'adm-src');
  assert.deepEqual([row!.upcomingEvents, row!.pendingEvents], [1, 2]);
  await run({ ...base, termsCheckedOn: null });
  assert.equal((await db.doc('eventSources/adm-src').get()).get('isActive'), false);
  await assert.rejects(run({ ...base, id: 'nope' }), (e: AdminError) => e.code === 'not-found');
});

test('掲載を止めると、終わっていないイベントをすべて外す', async () => {
  assert.deepEqual(await run({ action: 'takeDownSource', id: 'adm-src' }), { rejected: 3 });
  assert.equal((await db.doc('events/adm-ended').get()).get('status'), 'pending', '終わったものは触らない');
  assert.equal((await db.doc('events/adm-published').get()).get('status'), 'rejected');
});

test('週ごとの数字は、イベントから入れた行きたい場所を作った週で数え、どのペアかは返さない', async () => {
  const batch = db.batch();
  const sat = '2026-12-05';
  // その週は 11月30日(月)〜12月6日(日)
  const at = (iso: string) => Timestamp.fromDate(new Date(iso));
  batch.set(db.doc('pairs/adm-p1/places/a'), { eventId: 'e1', createdAt: at('2026-11-30T09:00:00+09:00') });
  batch.set(db.doc('pairs/adm-p1/places/b'), { eventId: 'e2', createdAt: at('2026-12-06T23:00:00+09:00') });
  batch.set(db.doc('pairs/adm-p2/places/c'), { eventId: 'e1', createdAt: at('2026-12-02T12:00:00+09:00') });
  batch.set(db.doc('pairs/adm-p2/places/d'), { createdAt: at('2026-12-02T12:00:00+09:00') });
  batch.set(db.doc('pairs/adm-p3/places/e'), { eventId: 'e3', createdAt: at('2026-12-07T00:00:00+09:00') });
  batch.set(db.doc('pairs/adm-p1/plans/x'), { placeIds: ['a'] });
  batch.set(db.doc('pairs/adm-p1/memories/m1'), { placeIds: ['a'] });
  batch.set(db.doc('pairs/adm-p2/plans/y'), { placeIds: ['c', 'd'] });
  await batch.commit();
  const [week, last] = (await run({ action: 'weeklyMetrics', weeks: 2 })) as Record<string, unknown>[];
  assert.deepEqual(week, { weekOf: sat, eventSaves: 3, pairsSaving: 2, savesPlanned: 2, savesVisited: 1 });
  assert.equal(last!.weekOf, '2026-11-28');
  await assert.rejects(run({ action: 'weeklyMetrics', weeks: 100 }), AdminError);
});

test('巡回の記録と、知らない action', async () => {
  await db.collection('crawlRuns').add({ kind: 'daily', startedAt: '2026-12-02T18:17:00Z', pagesFetched: 3, errors: [{ where: 'https://a.example/', message: 'timeout' }] });
  const runs = (await run({ action: 'crawlRuns' })) as { startedAt: string; errors: unknown[] }[];
  assert.equal(runs[0]!.startedAt, '2026-12-02T18:17:00Z');
  assert.deepEqual(runs[0]!.errors, [{ where: 'https://a.example/', message: 'timeout' }]);
  await assert.rejects(run({ action: 'deleteEverything' }), AdminError);
  await assert.rejects(run(null), AdminError);
});

test('イベントの一覧は、終わりが近い順に 100 件ずつ。続きは印 (next) から読み、全部は読まない', async () => {
  const batch = db.batch();
  for (let i = 0; i < 150; i++) {
    const n = String(i).padStart(3, '0');
    batch.set(db.doc(`events/page-${n}`), { regionId: 'tokyo', title: `page-${n}`, venueName: '', status: 'published', startsOn: '2026-12-01', endsOn: `2027-03-${String(1 + (i % 28)).padStart(2, '0')}`, closedDates: [] });
  }
  await batch.commit();
  type Page = { events: { id: string; endsOn: string }[]; next: { endsOn: string; id: string } | null };
  const first = (await run({ action: 'events', status: 'published' })) as Page;
  assert.equal(first.events.length, 100);
  assert.ok(first.next);
  const ends = first.events.map((e) => e.endsOn);
  assert.deepEqual(ends, [...ends].sort());
  const second = (await run({ action: 'events', status: 'published', cursor: first.next })) as Page;
  const all = [...first.events, ...second.events].map((e) => e.id);
  assert.equal(new Set(all).size, all.length, '重ならない');
  assert.equal(all.filter((x) => x.startsWith('page-')).length, 150);
  assert.equal(second.next, null);
  // 言葉で探すときも、続きの印で全部をたどれる
  const hit = (await run({ action: 'events', query: 'page-14' })) as Page;
  assert.deepEqual(hit.events.map((e) => e.id).sort(), ['page-140', 'page-141', 'page-142', 'page-143', 'page-144', 'page-145', 'page-146', 'page-147', 'page-148', 'page-149']);
  await assert.rejects(run({ action: 'events', cursor: { endsOn: 1, id: 'x' } }), (e: AdminError) => e.code === 'invalid-argument');
});
