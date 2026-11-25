// ペア解除から 30 日たったペアのデータを消す (毎日 1 回)。docs/service-design.md「プライバシーと別れた時の設計」。
// どれを消すかは purge.ts で決める。ここは Firestore と Storage を呼ぶだけにする。
import { onSchedule } from 'firebase-functions/v2/scheduler';
import { logger } from 'firebase-functions';
import { getApps, initializeApp } from 'firebase-admin/app';
import { Timestamp, getFirestore } from 'firebase-admin/firestore';
import { getStorage } from 'firebase-admin/storage';
import { PURGE_BATCH_SIZE, deletionCutoff, pairsToDelete, storagePrefix } from './purge.js';

export const purgeUnpairedPairs = onSchedule(
  { schedule: 'every day 04:00', timeZone: 'Asia/Tokyo', region: 'asia-northeast1' },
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

    for (const id of ids) {
      // 写真を先に消す。途中で失敗しても文書が残るので、翌日の実行でやり直せる
      await bucket.deleteFiles({ prefix: storagePrefix(id) });
      await db.recursiveDelete(db.collection('pairs').doc(id));
    }
    logger.info('解除から 30 日たったペアを消しました', { count: ids.length });
  },
);
