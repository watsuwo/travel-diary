// ペア解除から 30 日たったペアのデータを消す (毎日 1 回)。docs/PRODUCT.md「プライバシーと別れた時の設計」。
// どれを消すかは purge.ts で決める。ここは Firestore と Storage を呼ぶだけにする。
// unpairedAt はアプリ (FirestoreAppRepository.unpair) がサーバーの時刻 (Timestamp) で書く。ルールもそれだけを許す。
import { onSchedule } from 'firebase-functions/v2/scheduler';
import { logger } from 'firebase-functions';
import { getApps, initializeApp } from 'firebase-admin/app';
import { FieldValue, Timestamp, getFirestore } from 'firebase-admin/firestore';
import { getStorage } from 'firebase-admin/storage';
import { PURGE_BATCH_SIZE, deletionCutoff, pairsToDelete, pointsTo, relatedDocs, storagePrefix } from './purge.js';

export const purgeUnpairedPairs = onSchedule(
  // 時間の上限は既定 (60 秒) より長くする。ペアごとに try で囲み、1 つのペアで失敗しても (大きすぎて時間がかかるなど) ほかのペアは続ける
  { schedule: 'every day 04:00', timeZone: 'Asia/Tokyo', region: 'asia-northeast1', timeoutSeconds: 540 },
  async () => {
    if (getApps().length === 0) initializeApp();
    const db = getFirestore();
    const bucket = getStorage().bucket();
    const now = new Date();

    // unpairedAt で絞って読む (全件は読まない)。解除していないペアには unpairedAt がないので、ここに出てこない
    const snap = await db
      .collection('pairs')
      .where('unpairedAt', '<=', Timestamp.fromDate(deletionCutoff(now)))
      .limit(PURGE_BATCH_SIZE)
      .get();
    const ids = pairsToDelete(
      snap.docs.map((d) => {
        const at = d.get('unpairedAt');
        return { id: d.id, unpairedAt: at instanceof Timestamp ? at.toDate() : null };
      }),
      now,
    );

    const docs = new Map(snap.docs.map((d) => [d.id, d]));
    let deleted = 0;
    for (const id of ids) {
      try {
        // 写真を先に消す。途中で失敗しても文書が残るので、翌日の実行でやり直せる
        await bucket.deleteFiles({ prefix: storagePrefix(id) });
        // まだこのペアを指している users/{uid}.pairId と、使われなかった招待コードを片づける
        const { users, invite } = relatedDocs(docs.get(id)?.data() ?? {});
        await db.runTransaction(async (tx) => {
          const userRefs = users.map((path) => db.doc(path));
          const inviteRef = invite === null ? null : db.doc(invite);
          const userSnaps = await Promise.all(userRefs.map((ref) => tx.get(ref)));
          const inviteSnap = inviteRef === null ? null : await tx.get(inviteRef);
          userSnaps.forEach((u, i) => {
            if (pointsTo(u.data(), id)) tx.update(userRefs[i], { pairId: FieldValue.delete() });
          });
          if (inviteRef !== null && pointsTo(inviteSnap?.data(), id)) tx.delete(inviteRef);
        });
        await db.recursiveDelete(db.collection('pairs').doc(id));
        deleted++;
      } catch (e) {
        logger.error('ペアを消せなかった (翌日にやり直す)', { error: String(e) });
      }
    }
    logger.info('解除から 30 日たったペアを消しました', { count: deleted, failed: ids.length - deleted });
  },
);
