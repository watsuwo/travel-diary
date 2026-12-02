// 毎時の通知 (runScheduled) を、Firestore のエミュレーターで確かめる。`cd firebase && npm run test:suggestion` で動かす。
// いま 9 時・20 時の時間帯の人だけを読み、その人のペアにだけ送ること。
import { test, before } from 'node:test';
import assert from 'node:assert/strict';
import { getApps, initializeApp } from 'firebase-admin/app';
import { getFirestore, type Firestore } from 'firebase-admin/firestore';
import { runScheduled, ZONES_DOC } from './scheduledNotifications.js';

// 東京の 2026-12-03 20:00 (ニューヨークは 6:00)
const NOW = new Date('2026-12-03T11:00:00Z');

let db: Firestore;

before(async () => {
  const host = process.env.FIRESTORE_EMULATOR_HOST;
  assert.ok(host, 'エミュレーターの中で動かす (npm run test:suggestion)');
  await fetch(`http://${host}/emulator/v1/projects/demo-odekake/databases/(default)/documents`, { method: 'DELETE' });
  if (getApps().length === 0) initializeApp({ projectId: 'demo-odekake' });
  db = getFirestore();
  const tokyo = { timeZone: 'Asia/Tokyo', lang: 'ja' };
  const newYork = { timeZone: 'America/New_York', lang: 'ja' };
  const batch = db.batch();
  batch.set(db.doc(ZONES_DOC), { zones: ['Asia/Tokyo', 'America/New_York', 'Not/AZone'] });
  batch.set(db.doc('users/alice'), { pairId: 'p1', notifications: tokyo });
  batch.set(db.doc('users/bob'), { pairId: 'p1', notifications: newYork });
  batch.set(db.doc('users/carol'), { pairId: 'p2', notifications: newYork });
  batch.set(db.doc('users/dave'), { pairId: 'p2', notifications: newYork });
  // 抜けたあと (pairId がない) でも、members で入っているペアは見つける
  batch.set(db.doc('users/erin'), { notifications: tokyo });
  batch.set(db.doc('users/frank'), { pairId: 'p3', notifications: tokyo });
  const pair = (id: string, members: string[]) => {
    batch.set(db.doc(`pairs/${id}`), { members, names: Object.fromEntries(members.map((m) => [m, m])) });
    batch.set(db.doc(`pairs/${id}/plans/x`), { title: '水族館', date: '2026-12-04' });
  };
  pair('p1', ['alice', 'bob']);
  pair('p2', ['carol', 'dave']);
  pair('p3', ['erin', 'frank']);
  await batch.commit();
});

test('いま 20 時の人 (東京) にだけ、明日の予定を送る。ほかの時間帯の人・その人だけのペアには送らない', async () => {
  const sent: { uid: string; kind: string }[] = [];
  const n = await runScheduled(db, NOW, async (uid, kind) => {
    sent.push({ uid, kind });
  });
  sent.sort((a, b) => a.uid.localeCompare(b.uid));
  assert.deepEqual(sent, [
    { uid: 'alice', kind: 'planTomorrow' },
    { uid: 'erin', kind: 'planTomorrow' },
    { uid: 'frank', kind: 'planTomorrow' },
  ]);
  assert.equal(n, 3);
});

test('だれも 9 時・20 時でなければ、何も送らない', async () => {
  const sent: string[] = [];
  await runScheduled(db, new Date('2026-12-03T03:00:00Z'), async (uid) => {
    sent.push(uid);
  });
  assert.deepEqual(sent, []);
});
