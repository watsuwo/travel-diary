// 呼べる回数の上限を Firestore に記録する (rateLimits/{key})。決め方は rateLimit.ts。
// rateLimits はアプリからは読めも書けもしない (firestore.rules にないので)。管理者の権限で読み書きする。
import { createHash } from 'node:crypto';
import { getFirestore, Timestamp } from 'firebase-admin/firestore';
import { HttpsError } from 'firebase-functions/v2/https';
import { counted, isLimited, Limit } from './rateLimit.js';

/** 数える相手。key は文書の ID (uid_… か ip_…)。 */
export interface Subject {
  key: string;
  limit: Limit;
}

/** ログインした人ごとの相手。 */
export function byUser(uid: string, limit: Limit): Subject {
  return { key: `uid_${uid}`, limit };
}

/** 送り元の IP ごとの相手。IP はそのまま残さず、ハッシュにする。 */
export function byIp(ip: string | undefined, limit: Limit): Subject[] {
  if (!ip) return [];
  return [{ key: `ip_${createHash('sha256').update(ip).digest('hex').slice(0, 32)}`, limit }];
}

/** どれかが上限に達していたら resource-exhausted で断る。 */
export async function assertNotLimited(kind: string, subjects: Subject[], now = Date.now()): Promise<void> {
  const db = getFirestore();
  const snaps = await Promise.all(subjects.map((s) => db.doc(`rateLimits/${s.key}`).get()));
  if (snaps.some((snap, i) => isLimited(snap.get(kind), now, subjects[i].limit))) {
    throw new HttpsError('resource-exhausted', '回数が多すぎる。しばらくしてからやり直す');
  }
}

/** 1 回数える。記録は窓が過ぎたら要らない (expiresAt。TTL で消せる。docs/security.md)。 */
export async function count(kind: string, subjects: Subject[], now = Date.now()): Promise<void> {
  const db = getFirestore();
  await Promise.all(
    subjects.map((s) =>
      db.runTransaction(async (tx) => {
        const ref = db.doc(`rateLimits/${s.key}`);
        const next = counted((await tx.get(ref)).get(kind), now, s.limit);
        tx.set(ref, { [kind]: next, expiresAt: Timestamp.fromMillis(next.since + s.limit.windowMs) }, { merge: true });
      }),
    ),
  );
}
