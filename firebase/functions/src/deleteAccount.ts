// アカウントの削除 (呼び出し可能な関数)。docs/DESIGN.md「アカウントの削除」・docs/security.md。
// 消すのは呼んだ本人 (request.auth.uid) のものだけで、入力は受け取らない (ほかの人の uid を渡して消させられないように)。
// 途中で失敗しても、もう一度呼べば続きから片づく (どの手順も、やり直しても同じ結果になる)。
// Firebase Authentication のアカウントは最後に消す (先に消すと、失敗したときにやり直せない)。
import { getApps, initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { FieldPath, FieldValue, type Firestore, getFirestore } from 'firebase-admin/firestore';
import { getStorage } from 'firebase-admin/storage';
import { logger } from 'firebase-functions';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { OWN_POSTS, isSafeId, memoryPhotoPrefix, planCleanup } from './accountDeletion.js';
import { enforceAppCheck } from './appCheck.js';
import { byUser } from './limits.js';
import { JOIN_FAILURES_PER_USER } from './rateLimit.js';
import { pointsTo, storagePrefix } from './purge.js';

type Bucket = ReturnType<ReturnType<typeof getStorage>['bucket']>;

export const deleteAccount = onCall(
  { region: 'asia-northeast1', maxInstances: 10, timeoutSeconds: 300, enforceAppCheck },
  async (request) => {
    const uid = request.auth?.uid;
    if (!uid || !isSafeId(uid)) {
      throw new HttpsError('unauthenticated', 'ログインが要る');
    }
    if (getApps().length === 0) initializeApp();
    const db = getFirestore();
    const bucket = getStorage().bucket();

    // members で探す (users/{uid}.pairId は本人が書き換えられるので使わない)
    const mine = await db.collection('pairs').where('members', 'array-contains', uid).get();
    const plan = planCleanup(
      uid,
      mine.docs.map((d) => ({ id: d.id, members: d.get('members'), unpairedAt: d.get('unpairedAt') })),
    );
    for (const step of plan) {
      switch (step.kind) {
        case 'deletePair':
          // 探したあとに相手が加わっていたら、相手のいるペアとして片づける (相手のデータを消さない)
          if (!(await deletePair(db, bucket, step.pairId, uid))) {
            await unpair(db, step.pairId, uid);
            await removeMine(db, bucket, step.pairId, uid);
          }
          break;
        case 'unpairAndRemoveMine':
          await unpair(db, step.pairId, uid);
          await removeMine(db, bucket, step.pairId, uid);
          break;
        case 'removeMine':
          await removeMine(db, bucket, step.pairId, uid);
          break;
      }
    }

    // 自分の情報 (入っているペア・通知の設定・通知の端末・通知のまとめ・ためた通知)
    await db.recursiveDelete(db.doc(`users/${uid}`));
    // 呼べる回数の記録 (TTL でも消えるが、uid を残さない)
    await db.doc(`rateLimits/${byUser(uid, JOIN_FAILURES_PER_USER).key}`).delete();
    try {
      await getAuth().deleteUser(uid);
    } catch (e) {
      if ((e as { code?: string }).code !== 'auth/user-not-found') throw e;
    }
    logger.info('アカウントを削除しました', { pairs: plan.length });
    return {};
  },
);

/**
 * 自分だけのペアを、写真・使われなかった招待コードも含めて消す。消したら true。
 * 先に 1 つのトランザクションで、まだ自分だけのペアかを確かめて招待コードを消す (joinPair は招待コードを
 * 同じトランザクションで読むので、このあとはだれも加われない)。消すのはそのあと。
 * 相手が加わっていたら何もせず false を返す。
 */
async function deletePair(db: Firestore, bucket: Bucket, pairId: string, uid: string): Promise<boolean> {
  const pairRef = db.doc(`pairs/${pairId}`);
  const solo = await db.runTransaction(async (tx) => {
    const pair = await tx.get(pairRef);
    if (!pair.exists) return true;
    const members = pair.get('members');
    if (!Array.isArray(members) || members.length !== 1 || members[0] !== uid) return false;
    const code = pair.get('inviteCode');
    if (isSafeId(code)) {
      const inviteRef = db.doc(`invites/${code}`);
      if (pointsTo((await tx.get(inviteRef)).data(), pairId)) tx.delete(inviteRef);
    }
    return true;
  });
  if (!solo) return false;
  await bucket.deleteFiles({ prefix: storagePrefix(pairId) });
  await db.recursiveDelete(pairRef);
  return true;
}

/**
 * ペアを解除し、自分の呼び名を消す。解除の時刻はサーバーの時刻で、解除した人は自分
 * (アプリの解除と同じ形。相手に「ペアが解除されました」が届く。notifyPairChanged)。
 * 相手が先に解除していたら、解除の項目は変えない (30 日の数え始めを動かさない)。
 */
async function unpair(db: Firestore, pairId: string, uid: string): Promise<void> {
  const ref = db.doc(`pairs/${pairId}`);
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) return;
    const names = new FieldPath('names', uid);
    // 週末の案の好きな過ごし方も、本人の分を消す
    const genres = new FieldPath('weekend', 'genres', uid);
    if (snap.get('unpairedAt') == null) {
      tx.update(ref, 'unpairedAt', FieldValue.serverTimestamp(), 'unpairedBy', uid, names, FieldValue.delete(), genres, FieldValue.delete());
    } else {
      tx.update(ref, names, FieldValue.delete(), genres, FieldValue.delete());
    }
  });
}

/** ペアの下の、自分が作ったもの (と写真)・自分の「予定あり」の日・答えた記録・ハートを消す。相手のものは残す。 */
async function removeMine(db: Firestore, bucket: Bucket, pairId: string, uid: string): Promise<void> {
  const pairRef = db.doc(`pairs/${pairId}`);
  // 解除済みのペアの呼び名も消す (unpair を通らないとき)
  if ((await pairRef.get()).exists) {
    await pairRef.update(new FieldPath('names', uid), FieldValue.delete(), new FieldPath('weekend', 'genres', uid), FieldValue.delete());
  }
  const writer = db.bulkWriter();
  // 消す文書。同じ書き込みの中で、消した文書を書き換えない (自分の場所に付けた自分のハートなど)
  const deleted = new Set<string>();
  for (const { collection, field } of OWN_POSTS) {
    const snap = await pairRef.collection(collection).where(field, '==', uid).get();
    for (const d of snap.docs) {
      if (collection === 'memories') {
        await bucket.deleteFiles({ prefix: memoryPhotoPrefix(pairId, d.id) });
      }
      writer.delete(d.ref);
      deleted.add(d.ref.path);
    }
  }
  writer.delete(pairRef.collection('busy').doc(uid));
  // 相手が作った場所に付けた自分のハート
  const hearted = await pairRef.collection('places').where('hearts', 'array-contains', uid).get();
  for (const d of hearted.docs) {
    if (!deleted.has(d.ref.path)) writer.update(d.ref, { hearts: FieldValue.arrayRemove(uid) });
  }
  // 今日の質問に、いつ答えたか (答えの文は answers で消した)
  const answered = await pairRef.collection('questions').where(new FieldPath('answeredOn', uid), '>=', '').get();
  for (const d of answered.docs) writer.update(d.ref, new FieldPath('answeredOn', uid), FieldValue.delete());
  await writer.close();
}
