// Cloud Functions の入口。関数はここから export したものだけがデプロイされる (deploy-backend.yml)。
// 予定している関数 (docs/PRODUCT.md「システム構成」):
//   - 招待コードでペアに加わる (joinPair。判定は join.ts)
//   - 共有 URL の OGP の読み取り (fetchPlacePreview。外部サイトへのアクセスはここに閉じ込める)
//   - 通知の送信 (相手の動き。notifications.ts。決まりは notify.ts・docs/DESIGN.md の「通知」)
//   - 時刻で送る通知 (予定の前日・翌朝の「思い出にする？」・記念日・1年前の今日・削除の予告。scheduledNotifications.ts・schedule.ts)
//   - アカウントの削除 (deleteAccount。片づけ方は accountDeletion.ts)
//   - 思い出から外した写真・消した思い出の写真を Storage から消す (cleanUpMemoryPhotos。memoryPhotos.ts)
//   - 週末の案 (設定の保存・止める・別の案・この案で行く・木曜の夜の定期実行。suggestion/functions.ts)
//   - 運営の管理画面 (adminConsole。consoles/admin.ts・docs/consoles.md)
import { initializeApp } from 'firebase-admin/app';
import { FieldPath, FieldValue, getFirestore } from 'firebase-admin/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { enforceAppCheck } from './appCheck.js';
import { decideJoin, JoinError, parseJoinRequest } from './join.js';
import { assertNotLimited, byIp, byUser, count } from './limits.js';
import { JOIN_FAILURES_PER_IP, JOIN_FAILURES_PER_USER } from './rateLimit.js';

initializeApp();

/** 関数を置くリージョン。アプリの functionsRegion (app/lib/data/firebase_setup.dart) と合わせる。 */
const region = 'asia-northeast1';

/**
 * 招待コードでペアに加わる。呼ぶ人はログインしていること。
 * 入力: { code: 招待コード, name: 自分の呼び名 }。返り値: { pairId }。
 * members の変更・users/{uid} の pairId・使った招待コードの削除を、1 つのトランザクションで行う。
 * コードの総当たりで人のペアに入り込めないよう、コードが見つからなかった回数を人ごと・IP ごとに数え、
 * 多すぎたら断る (resource-exhausted。rateLimit.ts・docs/security.md)。
 * 招待コードは作ってから 24 時間で使えなくなる (INVITE_TTL_MS)。
 */
export const joinPair = onCall({ region, maxInstances: 10, enforceAppCheck }, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) {
    throw new HttpsError('unauthenticated', 'ログインが要る');
  }
  const subjects = [byUser(uid, JOIN_FAILURES_PER_USER), ...byIp(request.rawRequest?.ip, JOIN_FAILURES_PER_IP)];
  await assertNotLimited('joinFailures', subjects);
  try {
    const { code, name } = parseJoinRequest(request.data);
    const db = getFirestore();
    return await db.runTransaction(async (tx) => {
      const inviteRef = db.doc(`invites/${code}`);
      const userRef = db.doc(`users/${uid}`);
      const inviteSnap = await tx.get(inviteRef);
      const invite = inviteSnap.data();
      const pairRef = typeof invite?.pairId === 'string' ? db.doc(`pairs/${invite.pairId}`) : undefined;
      const pair = pairRef ? (await tx.get(pairRef)).data() : undefined;
      const user = (await tx.get(userRef)).data();
      // 呼んだ人がもう入っている、解除していないペア (users/{uid}.pairId は本人が書き換えられるので、これも見る)
      const mine = await tx.get(db.collection('pairs').where('members', 'array-contains', uid));
      const activePairIds = mine.docs.filter((d) => d.get('unpairedAt') == null).map((d) => d.id);

      const decision = decideJoin({
        uid,
        code,
        invite,
        inviteCreatedAt: inviteSnap.createTime?.toDate(),
        now: new Date(),
        pair,
        user,
        activePairIds,
      });
      if (decision.kind === 'join' && pairRef) {
        tx.update(pairRef, 'members', FieldValue.arrayUnion(uid), new FieldPath('names', uid), name);
        tx.delete(inviteRef);
      }
      tx.set(userRef, { pairId: decision.pairId }, { merge: true });
      return { pairId: decision.pairId };
    });
  } catch (e) {
    if (e instanceof JoinError) {
      // コードの形が違う・見つからない・期限切れを数える (総当たりはここに出る)
      if (e.code === 'not-found' || e.code === 'invalid-argument' || e.code === 'permission-denied') {
        await count('joinFailures', subjects);
      }
      throw new HttpsError(e.code, e.message);
    }
    throw e;
  }
});

export { purgeUnpairedPairs } from './purgeUnpairedPairs.js';
export { cleanUpMemoryPhotos } from './memoryPhotos.js';
export { deleteAccount } from './deleteAccount.js';
export { fetchPlacePreview } from './fetchPlacePreview.js';
export {
  notifyPlaceSaved,
  notifyPlanAdded,
  notifyMemoryAdded,
  notifyPairChanged,
  notifyQuestionAnswered,
  flushNotificationQueue,
} from './notifications.js';
export { sendScheduledNotifications, trackNotificationZone } from './scheduledNotifications.js';
export {
  saveWeekendSettings,
  stopWeekendSuggestions,
  skipSuggestion,
  acceptSuggestion,
  sendWeekendSuggestions,
} from './suggestion/functions.js';
export { adminConsole } from './consoles/admin.js';
