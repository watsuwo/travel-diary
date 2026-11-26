// 通知を送る (docs/DESIGN.md の「通知」)。何を送るかは notify.ts で決め、ここは Firestore と Cloud Messaging を呼ぶだけにする。
//
// 使う文書 (サーバーだけが読み書きする。firestore.rules にないのでアプリからは読めない):
//   users/{uid}.notifications          受け取る人の設定 (言語・時間帯・中身を出すか・種類ごとのオン・オフ)。アプリが書く
//   users/{uid}/devices/{fid}          通知を受け取る端末 (Firebase のインストール ID)。アプリが書く (本人だけ)
//   users/{uid}/notifyState/placeSaved 相手の保存をまとめている状態
//   users/{uid}/notifyQueue/{id}       夜のあいだにためた通知。毎時の flushNotificationQueue が朝に送る
import { getApps, initializeApp } from 'firebase-admin/app';
import { getFirestore, type DocumentData, type DocumentReference } from 'firebase-admin/firestore';
import { getMessaging } from 'firebase-admin/messaging';
import { logger } from 'firebase-functions';
import { onDocumentCreated, onDocumentUpdated, onDocumentWritten } from 'firebase-functions/v2/firestore';
import { onSchedule } from 'firebase-functions/v2/scheduler';
import {
  buildMessage,
  CATEGORY,
  coalesce,
  creationTarget,
  DEFERRABLE,
  isQuiet,
  matchedTarget,
  mergeQueued,
  pairAllows,
  pairTargets,
  parseSettings,
  partnerName,
  proposalDeclinedTarget,
  questionTargets,
  routeFor,
  wants,
  type CoalesceState,
  type MessageVars,
  type NotificationKind,
  type QueuedNotification,
} from './notify.js';

const region = 'asia-northeast1';

function db() {
  if (getApps().length === 0) initializeApp();
  return getFirestore();
}

/** 送れなかった端末のうち、もう使えないもの (消してよいもの)。 */
const DEAD_TOKEN = new Set(['messaging/registration-token-not-registered', 'messaging/invalid-registration-token', 'messaging/invalid-argument']);

/** 1 人に、1 つの通知をすぐ送る。設定と言語で文を作る。 */
export async function sendNow(uid: string, kind: NotificationKind, vars: MessageVars, route: string, settingsRaw?: unknown): Promise<void> {
  const fs = db();
  const settings = parseSettings(settingsRaw ?? (await fs.doc(`users/${uid}`).get()).get('notifications'));
  const devices = await fs.collection(`users/${uid}/devices`).get();
  const fids = devices.docs.map((d) => d.id);
  if (fids.length === 0) return;
  const { title, body } = buildMessage(kind, vars, { lang: settings.lang, hideContent: settings.hideContent });
  // 保存は 1 つの通知を差し替えて件数を増やす (Android は tag、iOS は apns-collapse-id)
  const tag = kind === 'placeSaved' ? 'placeSaved' : undefined;
  const res = await getMessaging().sendEachForMulticast({
    fids,
    notification: body === '' ? { title } : { title, body },
    data: { kind, route },
    android: { notification: { channelId: CATEGORY[kind], ...(tag ? { tag } : {}) } },
    apns: tag ? { headers: { 'apns-collapse-id': tag } } : undefined,
  });
  // 使えなくなった端末を片づける
  await Promise.all(
    res.responses.map((r, i) =>
      !r.success && r.error && DEAD_TOKEN.has(r.error.code) ? fs.doc(`users/${uid}/devices/${fids[i]}`).delete() : null,
    ),
  );
  // 中身 (場所の名前など) はログに出さない
  logger.info('通知を送った', { kind, sent: res.successCount, failed: res.failureCount });
}

/** 設定でオフなら送らず、夜なら朝まで待たせ、そうでなければすぐ送る。 */
async function deliver(uid: string, kind: NotificationKind, vars: MessageVars, route: string, now = new Date()): Promise<void> {
  const fs = db();
  const raw = (await fs.doc(`users/${uid}`).get()).get('notifications');
  const settings = parseSettings(raw);
  if (!wants(kind, settings)) return;
  if (DEFERRABLE.has(kind) && isQuiet(now, settings.timeZone)) {
    const item: QueuedNotification = { kind, vars, route, at: now.getTime() };
    await fs.collection(`users/${uid}/notifyQueue`).add(item);
    return;
  }
  await sendNow(uid, kind, vars, route, raw);
}

async function pairOf(pairId: string): Promise<DocumentData | undefined> {
  return (await db().doc(`pairs/${pairId}`).get()).data();
}

/** 相手が行きたい場所を保存した。30 分のあいだの保存は、1 つの通知にまとめる。 */
export const notifyPlaceSaved = onDocumentCreated({ document: 'pairs/{pairId}/places/{placeId}', region }, async (event) => {
  const place = event.data?.data();
  const pair = await pairOf(event.params.pairId);
  if (!place || !pairAllows(pair, 'placeSaved')) return;
  const t = creationTarget(place.addedBy, pair?.members, 'placeSaved');
  if (!t) return;
  const fs = db();
  const stateRef = fs.doc(`users/${t.to}/notifyState/placeSaved`);
  const name = typeof place.name === 'string' ? place.name : '';
  const state = await fs.runTransaction(async (tx) => {
    const next = coalesce((await tx.get(stateRef)).data() as CoalesceState | undefined, name, Date.now());
    tx.set(stateRef, next);
    return next;
  });
  const lang = parseSettings((await fs.doc(`users/${t.to}`).get()).get('notifications')).lang;
  const vars: MessageVars = { partner: partnerName(pair?.names, place.addedBy, lang), place: state.firstPlace, count: state.count };
  await deliver(t.to, 'placeSaved', vars, routeFor('placeSaved', { placeId: event.params.placeId, count: state.count }));
});

/** 相手のハートで、ふたりとも行きたい場所になった。 */
export const notifyMatched = onDocumentUpdated({ document: 'pairs/{pairId}/places/{placeId}', region }, async (event) => {
  const before = event.data?.before.data();
  const after = event.data?.after.data();
  const pair = await pairOf(event.params.pairId);
  if (!before || !after || !pairAllows(pair, 'matched')) return;
  const t = matchedTarget(before.hearts, after.hearts, pair?.members);
  if (!t) return;
  await deliver(t.to, 'matched', { partner: '', place: String(after.name ?? '') } /* 文に相手の名前は使わない */, routeFor('matched', { placeId: event.params.placeId }));
});

/** 相手が予定を入れた。 */
export const notifyPlanAdded = onDocumentCreated({ document: 'pairs/{pairId}/plans/{planId}', region }, async (event) => {
  const plan = event.data?.data();
  const pair = await pairOf(event.params.pairId);
  if (!plan || !pairAllows(pair, 'planAdded')) return;
  const t = creationTarget(plan.createdBy, pair?.members, 'planAdded');
  if (!t) return;
  const lang = parseSettings((await db().doc(`users/${t.to}`).get()).get('notifications')).lang;
  const date = typeof plan.date === 'string' ? plan.date : undefined;
  await deliver(t.to, 'planAdded', { partner: partnerName(pair?.names, plan.createdBy, lang), plan: String(plan.title ?? ''), date }, routeFor('planAdded', { date }));
});

/** 相手が思い出を残した。 */
export const notifyMemoryAdded = onDocumentCreated({ document: 'pairs/{pairId}/memories/{memoryId}', region }, async (event) => {
  const memory = event.data?.data();
  const pair = await pairOf(event.params.pairId);
  if (!memory || !pairAllows(pair, 'memoryAdded')) return;
  const t = creationTarget(memory.createdBy, pair?.members, 'memoryAdded');
  if (!t) return;
  const lang = parseSettings((await db().doc(`users/${t.to}`).get()).get('notifications')).lang;
  await deliver(
    t.to,
    'memoryAdded',
    { partner: partnerName(pair?.names, memory.createdBy, lang), memory: String(memory.title ?? '') },
    routeFor('memoryAdded', { memoryId: event.params.memoryId }),
  );
});

/** 相手が「この日どう？」を送った。 */
export const notifyProposalReceived = onDocumentCreated({ document: 'pairs/{pairId}/proposals/{proposalId}', region }, async (event) => {
  const proposal = event.data?.data();
  const pair = await pairOf(event.params.pairId);
  if (!proposal || !pairAllows(pair, 'proposalReceived')) return;
  const t = creationTarget(proposal.createdBy, pair?.members, 'proposalReceived');
  if (!t) return;
  const lang = parseSettings((await db().doc(`users/${t.to}`).get()).get('notifications')).lang;
  const dates = Array.isArray(proposal.dates) ? proposal.dates.filter((d): d is string => typeof d === 'string').sort() : [];
  await deliver(
    t.to,
    'proposalReceived',
    { partner: partnerName(pair?.names, proposal.createdBy, lang), place: String(proposal.title ?? ''), date: dates[0], count: dates.length },
    routeFor('proposalReceived', {}),
  );
});

/** 相手が「どの日も都合が悪い」を押した。 */
export const notifyProposalDeclined = onDocumentUpdated({ document: 'pairs/{pairId}/proposals/{proposalId}', region }, async (event) => {
  const before = event.data?.before.data();
  const after = event.data?.after.data();
  const pair = await pairOf(event.params.pairId);
  if (!pairAllows(pair, 'proposalDeclined')) return;
  const t = proposalDeclinedTarget(before, after, pair?.members);
  if (!t) return;
  const lang = parseSettings((await db().doc(`users/${t.to}`).get()).get('notifications')).lang;
  const other = (pair?.members as string[] | undefined)?.find((u) => u !== t.to) ?? '';
  await deliver(t.to, 'proposalDeclined', { partner: partnerName(pair?.names, other, lang), place: String(after?.title ?? '') }, routeFor('proposalDeclined', {}));
});

/** 相手が加わった・解除された。 */
export const notifyPairChanged = onDocumentUpdated({ document: 'pairs/{pairId}', region }, async (event) => {
  const before = event.data?.before.data();
  const after = event.data?.after.data();
  for (const t of pairTargets(before, after)) {
    const lang = parseSettings((await db().doc(`users/${t.to}`).get()).get('notifications')).lang;
    const other = (after?.members as string[] | undefined)?.find((u) => u !== t.to) ?? '';
    await deliver(t.to, t.kind, { partner: partnerName(after?.names, other, lang) }, routeFor(t.kind, {}));
  }
});

/** 相手が今日の質問に答えた・答え合わせができた。答えの文は読まない (questions には日付しかない)。 */
export const notifyQuestionAnswered = onDocumentWritten({ document: 'pairs/{pairId}/questions/{questionId}', region }, async (event) => {
  const before = event.data?.before.data();
  const after = event.data?.after.data();
  const pair = await pairOf(event.params.pairId);
  if (!after || !pairAllows(pair, 'partnerAnswered')) return;
  for (const t of questionTargets(before?.answeredOn, after.answeredOn, pair?.members)) {
    const lang = parseSettings((await db().doc(`users/${t.to}`).get()).get('notifications')).lang;
    const other = (pair?.members as string[] | undefined)?.find((u) => u !== t.to) ?? '';
    await deliver(t.to, t.kind, { partner: partnerName(pair?.names, other, lang) }, routeFor(t.kind, {}));
  }
});

/** 夜のあいだにためた通知を、その人の時間帯で鳴らしてよい時刻になったら送る (毎時)。 */
export const flushNotificationQueue = onSchedule({ schedule: 'every 1 hours', region }, async () => {
  const fs = db();
  const queued = await fs.collectionGroup('notifyQueue').get();
  const byUser = new Map<string, { items: QueuedNotification[]; refs: DocumentReference[] }>();
  for (const d of queued.docs) {
    const uid = d.ref.parent.parent?.id;
    if (!uid) continue;
    const entry = byUser.get(uid) ?? { items: [], refs: [] };
    entry.items.push(d.data() as QueuedNotification);
    entry.refs.push(d.ref);
    byUser.set(uid, entry);
  }
  const now = new Date();
  for (const [uid, { items, refs }] of byUser) {
    const raw = (await fs.doc(`users/${uid}`).get()).get('notifications');
    if (isQuiet(now, parseSettings(raw).timeZone)) continue;
    // 朝から何件も鳴らさない。種類ごとに 1 つにし、新しい 3 つまで
    for (const it of mergeQueued(items).slice(0, 3)) {
      await sendNow(uid, it.kind, it.vars, it.route, raw);
    }
    const batch = fs.batch();
    for (const r of refs) batch.delete(r);
    await batch.commit();
  }
});
