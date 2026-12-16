// 思い出に最後の日 (endDate) を書く移行 (2026-12-16。docs/data-model.md の memories)。
//
// - endDate がない思い出に書く。予定から作り、日付が予定の初日のままなら予定の最後の日、
//   そうでなければ date と同じ日 (1 日の思い出)。
// - 書く前に、すべてのペアの plans・memories を JSON に書き出す (バックアップ)。
// - updatedAt は変えない (並び順と「直した時刻」を動かさない)。写真は変えないので、写真を消す関数も動かない。
//
// 使い方 (firebase/functions で npm ci 済み・gcloud auth application-default login 済み):
//   node scripts/migrate-memory-end-date.mjs                # 何を書くかを出すだけ
//   node scripts/migrate-memory-end-date.mjs --write        # バックアップを取ってから書く
import { createRequire } from 'node:module';
import { mkdirSync, writeFileSync } from 'node:fs';
import { homedir } from 'node:os';
import { join } from 'node:path';

const require = createRequire(new URL('../functions/package.json', import.meta.url));
const { initializeApp } = require('firebase-admin/app');
const { getFirestore } = require('firebase-admin/firestore');

const PROJECT = 'odekake-techo';
const write = process.argv.includes('--write');
initializeApp({ projectId: PROJECT });
const db = getFirestore();

const plain = (v) => JSON.parse(JSON.stringify(v, (_, x) => (x && typeof x.toDate === 'function' ? x.toDate().toISOString() : x)));

const backup = { project: PROJECT, at: new Date().toISOString(), pairs: {} };
const changes = [];
for (const pair of (await db.collection('pairs').get()).docs) {
  const plans = await pair.ref.collection('plans').get();
  const memories = await pair.ref.collection('memories').get();
  backup.pairs[pair.id] = {
    plans: Object.fromEntries(plans.docs.map((d) => [d.id, plain(d.data())])),
    memories: Object.fromEntries(memories.docs.map((d) => [d.id, plain(d.data())])),
  };
  const planById = new Map(plans.docs.map((d) => [d.id, d.data()]));
  for (const m of memories.docs) {
    const data = m.data();
    if (typeof data.endDate === 'string') continue;
    const plan = data.planId ? planById.get(data.planId) : undefined;
    const fromPlan = plan && plan.date === data.date && typeof plan.endDate === 'string' && plan.endDate > data.date;
    const endDate = fromPlan ? plan.endDate : data.date;
    changes.push({ ref: m.ref, pair: pair.id, id: m.id, title: data.title, date: data.date, endDate, fromPlan: !!fromPlan });
  }
}

const memoryCount = Object.values(backup.pairs).reduce((n, p) => n + Object.keys(p.memories).length, 0);
console.log(`ペア ${Object.keys(backup.pairs).length}・思い出 ${memoryCount} 件のうち、最後の日を書くもの ${changes.length} 件`);
for (const c of changes) {
  console.log(`  ${c.date} 〜 ${c.endDate}${c.fromPlan ? ' (予定の期間)' : ''}  ${c.pair}/${c.id}`);
}
if (!write) {
  console.log('書いていません。書くときは --write を付けてください。');
  process.exit(0);
}

const dir = join(homedir(), 'odekake-backups');
mkdirSync(dir, { recursive: true, mode: 0o700 });
const file = join(dir, `memories-before-end-date-${backup.at.replace(/[:.]/g, '-')}.json`);
writeFileSync(file, JSON.stringify(backup, null, 2), { mode: 0o600 });
console.log(`バックアップ: ${file}`);

for (let i = 0; i < changes.length; i += 400) {
  const batch = db.batch();
  for (const c of changes.slice(i, i + 400)) batch.update(c.ref, { endDate: c.endDate });
  await batch.commit();
}
console.log(`${changes.length} 件に最後の日を書きました。`);
