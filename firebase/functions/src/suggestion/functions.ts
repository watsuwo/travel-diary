// 週末の案の、アプリから呼ぶ関数 (onCall) と、木曜の夜に案を作って知らせる定期実行。
// 中身は onCall の外の関数 (saveSettings・accept など) に置き、エミュレーターで確かめる (functions.emulator.ts)。
// 決まりは docs/PRODUCT.md・docs/DESIGN.md の「週末の案」、守りは docs/security.md。
// 案・設定はアプリから直接書けない (firestore.rules)。変えるのはここを通したときだけ。
import { getApps, initializeApp } from 'firebase-admin/app';
import { FieldPath, FieldValue, type Firestore, getFirestore } from 'firebase-admin/firestore';
import { logger } from 'firebase-functions';
import { HttpsError, onCall, type CallableRequest } from 'firebase-functions/v2/https';
import { onSchedule } from 'firebase-functions/v2/scheduler';
import { enforceAppCheck } from '../appCheck.js';
import { assertNotLimited, byUser, count } from '../limits.js';
import { sendNow } from '../notifications.js';
import { parseSettings, routeFor, wants, type MessageVars } from '../notify.js';
import { WEEKEND_SAVES_PER_USER } from '../rateLimit.js';
import { localYmd } from '../schedule.js';
import { weekendSaturday } from './compose.js';
import { generateSuggestion, sharedMaterials, type SuggestionDoc } from './generate.js';
import { parseAcceptRequest, parseSettingsRequest, parseSkipRequest, planFromSuggestion, RequestError, suggestionPlanId } from './requests.js';

const region = 'asia-northeast1';
/** 案の日付を決める時間帯。いまは東京のまわりだけで届けている。 */
const TIME_ZONE = 'Asia/Tokyo';

function db(): Firestore {
  if (getApps().length === 0) initializeApp();
  return getFirestore();
}

function signedIn(request: CallableRequest): string {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError('unauthenticated', 'ログインが要る');
  return uid;
}

/**
 * 呼んだ人の、相手のいる解除していないペア。members で探す (users/{uid}.pairId は本人が書き換えられるので使わない)。
 * 週末の案はふたりで使う機能なので、相手が加わる前は failed-precondition。
 */
async function pairOf(fs: Firestore, uid: string): Promise<string> {
  const mine = await fs.collection('pairs').where('members', 'array-contains', uid).get();
  const pair = mine.docs.find((d) => d.get('unpairedAt') == null);
  const members = pair?.get('members');
  if (!pair || !Array.isArray(members) || members.length < 2) throw new RequestError('failed-precondition', '相手のいるペアがない');
  return pair.id;
}

/** 入力や状態の誤り (RequestError) を、アプリに返すエラーにする。 */
async function handle<T>(f: () => Promise<T>): Promise<T> {
  try {
    return await f();
  } catch (e) {
    if (e instanceof RequestError) throw new HttpsError(e.code, e.message);
    throw e;
  }
}

/**
 * 週末の案の設定の保存。入力: { stationId, genres }。好きな過ごし方は自分の分だけ変わる (相手の分は相手が選ぶ)。
 * 止めていた・はじめての保存なら、その週の案がまだなければその場で作る。返り値: { suggestion: 作った結果 | null }。
 */
export const saveWeekendSettings = onCall({ region, maxInstances: 10, enforceAppCheck }, async (request) => {
  const uid = signedIn(request);
  const subjects = [byUser(uid, WEEKEND_SAVES_PER_USER)];
  await assertNotLimited('weekendSaves', subjects);
  await count('weekendSaves', subjects);
  return handle(() => saveSettings(db(), uid, request.data, localYmd(new Date(), TIME_ZONE)));
});

export async function saveSettings(fs: Firestore, uid: string, data: unknown, today: string): Promise<{ suggestion: string | null }> {
  const { stationId, genres } = parseSettingsRequest(data);
  const pairId = await pairOf(fs, uid);
  const station = (await fs.doc(`stations/${stationId}`).get()).data();
  if (!station || typeof station.name !== 'string') throw new RequestError('not-found', '駅が見つからない');
  // 駅の位置は、行きたい場所を「駅から近い順」に並べるためにアプリへ渡す
  const stationLat = Number(station.lat);
  const stationLng = Number(station.lng);
  if (!Number.isFinite(stationLat) || !Number.isFinite(stationLng)) throw new RequestError('not-found', '駅の位置が見つからない');
  const pairRef = fs.doc(`pairs/${pairId}`);
  const wasActive = await fs.runTransaction(async (tx) => {
    const before = (await tx.get(pairRef)).get('weekend') as { active?: unknown } | undefined;
    tx.update(
      pairRef,
      new FieldPath('weekend', 'active'), true,
      new FieldPath('weekend', 'stationId'), stationId,
      new FieldPath('weekend', 'stationName'), station.name,
      new FieldPath('weekend', 'stationLat'), stationLat,
      new FieldPath('weekend', 'stationLng'), stationLng,
      new FieldPath('weekend', 'genres', uid), genres,
      new FieldPath('weekend', 'updatedAt'), FieldValue.serverTimestamp(),
    );
    return before?.active === true;
  });
  if (wasActive) return { suggestion: null };
  const result = await generateSuggestion(fs, { pairId, today });
  return { suggestion: result.kind };
}

/** 週末の案を止める (ふたりの分)。駅と好きな過ごし方は残す。入力は受け取らない。 */
export const stopWeekendSuggestions = onCall({ region, maxInstances: 10, enforceAppCheck }, async (request) => {
  const uid = signedIn(request);
  return handle(() => stopSuggestions(db(), uid));
});

export async function stopSuggestions(fs: Firestore, uid: string): Promise<Record<string, never>> {
  const pairId = await pairOf(fs, uid);
  await fs.doc(`pairs/${pairId}`).update(new FieldPath('weekend', 'active'), false, new FieldPath('weekend', 'updatedAt'), FieldValue.serverTimestamp());
  return {};
}

/**
 * 別の案を見る。入力: { weekId: その週末の土曜, reason }。今週の案だけ。1 週に 5 回まで (generate.ts の MAX_SKIPS_PER_WEEK)。
 * 返り値: { result: 'created' (次の案にした) | 'existing' (決めたあと・ほかの操作と重なった) | 'noCandidates' | 'skipLimit' | ... }。
 */
export const skipSuggestion = onCall({ region, maxInstances: 10, enforceAppCheck }, async (request) => {
  const uid = signedIn(request);
  return handle(() => skip(db(), uid, request.data, localYmd(new Date(), TIME_ZONE)));
});

export async function skip(fs: Firestore, uid: string, data: unknown, today: string): Promise<{ result: string }> {
  const { skip } = parseSkipRequest(data, weekendSaturday(today));
  const pairId = await pairOf(fs, uid);
  const result = await generateSuggestion(fs, { pairId, today, skip });
  return { result: result.kind };
}

/**
 * この案で行く。入力: { weekId }。案の日にふたりの予定を作り、案を決めたことにする (1 つのトランザクション)。
 * 二重に押されても、予定は 1 つ (ID をペアと週から決める)。過ぎた日の案は決められない。返り値: { planId, date }。
 */
export const acceptSuggestion = onCall({ region, maxInstances: 10, enforceAppCheck }, async (request) => {
  const uid = signedIn(request);
  return handle(() => accept(db(), uid, request.data, localYmd(new Date(), TIME_ZONE)));
});

export async function accept(fs: Firestore, uid: string, data: unknown, today: string): Promise<{ planId: string; date: string }> {
  const { weekId } = parseAcceptRequest(data, weekendSaturday(today));
  const pairId = await pairOf(fs, uid);
  const ref = fs.doc(`pairs/${pairId}/suggestions/${weekId}`);
  const planId = suggestionPlanId(pairId, weekId);
  const planRef = fs.doc(`pairs/${pairId}/plans/${planId}`);
  return fs.runTransaction(async (tx) => {
    const doc = (await tx.get(ref)).data() as SuggestionDoc | undefined;
    if (!doc) throw new RequestError('not-found', '案がない');
    if (doc.status === 'accepted') return { planId, date: doc.date };
    if (doc.date < today) throw new RequestError('failed-precondition', '案の日が過ぎた');
    if ((await tx.get(planRef)).exists) throw new RequestError('failed-precondition', '予定がもうある');
    tx.create(planRef, planFromSuggestion(doc, uid, weekId));
    tx.update(ref, { status: 'accepted', acceptedBy: uid, acceptedAt: FieldValue.serverTimestamp() });
    return { planId, date: doc.date };
  });
}

/**
 * 木曜の 20 時 (東京) に、週末の案を使っているペアの今週末の案を作り、作れたらふたりに知らせる (weekendIdea)。
 * 案がない (ふたりとも予定がある・材料が足りない) 週は知らせない。もう案があるペア (設定したときに作った) にも送らない。
 * ペアごとに try で囲み、1 つのペアで失敗してもほかのペアは続ける。
 */
export const sendWeekendSuggestions = onSchedule(
  { schedule: '0 20 * * 4', timeZone: TIME_ZONE, region, timeoutSeconds: 540 },
  async () => {
    const tally = await runWeekly(db(), localYmd(new Date(), TIME_ZONE), sendNow);
    // 中身 (案のタイトル・場所) はログに出さない
    logger.info('週末の案を作った', tally);
  },
);

type Send = (uid: string, kind: 'weekendIdea', vars: MessageVars, route: string, settingsRaw?: unknown) => Promise<void>;

/** 週末の案を使っているペアごとに案を作り、作れたらふたりに知らせる。結果の種類ごとの数を返す。 */
export async function runWeekly(fs: Firestore, today: string, send: Send): Promise<Record<string, number>> {
  const pairs = await fs.collection('pairs').where(new FieldPath('weekend', 'active'), '==', true).get();
  const tally: Record<string, number> = {};
  // 同じ地域のペアは、イベント・スポットを 1 回だけ読む
  const materials = sharedMaterials(fs);
  for (const p of pairs.docs) {
    try {
      const result = await generateSuggestion(fs, { pairId: p.id, today, materials });
      tally[result.kind] = (tally[result.kind] ?? 0) + 1;
      if (result.kind !== 'created') continue;
      const members = (p.get('members') as unknown[]).filter((m): m is string => typeof m === 'string').slice(0, 2);
      for (const uid of members) {
        const raw = (await fs.doc(`users/${uid}`).get()).get('notifications');
        if (!wants('weekendIdea', parseSettings(raw))) continue;
        await send(uid, 'weekendIdea', { partner: '', plan: result.doc.title, date: result.doc.date }, routeFor('weekendIdea', {}), raw);
      }
    } catch (e) {
      logger.error('ペアの週末の案を作れなかった', { error: String(e) });
    }
  }
  return tally;
}
