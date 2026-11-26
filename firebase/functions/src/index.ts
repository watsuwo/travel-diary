// Cloud Functions の入口。関数はここから export したものだけがデプロイされる (deploy-backend.yml)。
// 予定している関数 (docs/PRODUCT.md「システム構成」):
//   - 招待コードでペアに加わる (joinPair。判定は join.ts)
//   - 共有 URL の OGP の読み取り (fetchPlacePreview。外部サイトへのアクセスはここに閉じ込める)
//   - 通知の送信 (相手の動き。notifications.ts。決まりは notify.ts・docs/DESIGN.md の「通知」)
//   - 時刻で送る通知 (予定の前日・翌朝の「思い出にする？」・記念日・1年前の今日・削除の予告。scheduledNotifications.ts・schedule.ts)
import { initializeApp } from 'firebase-admin/app';
import { FieldPath, FieldValue, getFirestore } from 'firebase-admin/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { decideJoin, JoinError, parseJoinRequest } from './join.js';

initializeApp();

/** 関数を置くリージョン。アプリの functionsRegion (app/lib/data/firebase_setup.dart) と合わせる。 */
const region = 'asia-northeast1';

/**
 * 招待コードでペアに加わる。呼ぶ人はログインしていること。
 * 入力: { code: 招待コード, name: 自分の呼び名 }。返り値: { pairId }。
 * members の変更・users/{uid} の pairId・使った招待コードの削除を、1 つのトランザクションで行う。
 */
export const joinPair = onCall({ region }, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) {
    throw new HttpsError('unauthenticated', 'ログインが要る');
  }
  try {
    const { code, name } = parseJoinRequest(request.data);
    const db = getFirestore();
    return await db.runTransaction(async (tx) => {
      const inviteRef = db.doc(`invites/${code}`);
      const userRef = db.doc(`users/${uid}`);
      const invite = (await tx.get(inviteRef)).data();
      const pairRef = typeof invite?.pairId === 'string' ? db.doc(`pairs/${invite.pairId}`) : undefined;
      const pair = pairRef ? (await tx.get(pairRef)).data() : undefined;
      const user = (await tx.get(userRef)).data();

      const decision = decideJoin({ uid, invite, pair, user });
      if (decision.kind === 'join' && pairRef) {
        tx.update(pairRef, 'members', FieldValue.arrayUnion(uid), new FieldPath('names', uid), name);
        tx.delete(inviteRef);
      }
      tx.set(userRef, { pairId: decision.pairId }, { merge: true });
      return { pairId: decision.pairId };
    });
  } catch (e) {
    if (e instanceof JoinError) {
      throw new HttpsError(e.code, e.message);
    }
    throw e;
  }
});

export { purgeUnpairedPairs } from './purgeUnpairedPairs.js';
export { fetchPlacePreview } from './fetchPlacePreview.js';
export {
  notifyPlaceSaved,
  notifyMatched,
  notifyPlanAdded,
  notifyMemoryAdded,
  notifyProposalReceived,
  notifyProposalDeclined,
  notifyPairChanged,
  notifyQuestionAnswered,
  flushNotificationQueue,
} from './notifications.js';
export { sendScheduledNotifications } from './scheduledNotifications.js';
