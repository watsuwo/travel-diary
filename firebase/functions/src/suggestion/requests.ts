// 週末の案の、アプリから呼ぶ関数 (functions.ts) の入力の確かめと、案から予定を作る形。
// Firestore を呼ばない純粋な関数だけにしてテストする (requests.test.ts)。
import { createHash } from 'node:crypto';
import { FieldValue } from 'firebase-admin/firestore';
import { GENRES, type Genre } from './compose.js';
import type { Skip, SuggestionDoc } from './generate.js';

/** 好きな過ごし方は、1 人 3 つまで (docs/DESIGN.md「13 週末の案の設定」)。 */
export const MAX_GENRES = 3;

export class RequestError extends Error {
  constructor(
    readonly code: 'invalid-argument' | 'failed-precondition' | 'not-found',
    message: string,
  ) {
    super(message);
  }
}

function record(data: unknown): Record<string, unknown> {
  if (data === null || typeof data !== 'object' || Array.isArray(data)) throw new RequestError('invalid-argument', '入力の形が違う');
  return data as Record<string, unknown>;
}

/** Firestore の文書の ID に使える、短い ID だけ (パスの区切りや `..` を渡させない)。 */
function id(v: unknown, name: string): string {
  if (typeof v !== 'string' || !/^[A-Za-z0-9_-]{1,64}$/.test(v)) throw new RequestError('invalid-argument', `${name} の形が違う`);
  return v;
}

/** 週末の案の設定の保存: { stationId, genres }。genres は自分の分だけ。 */
export function parseSettingsRequest(data: unknown): { stationId: string; genres: Genre[] } {
  const r = record(data);
  const stationId = id(r.stationId, 'stationId');
  if (!Array.isArray(r.genres) || r.genres.length > MAX_GENRES) throw new RequestError('invalid-argument', `genres は ${MAX_GENRES} つまで`);
  const genres: Genre[] = [];
  for (const g of r.genres) {
    if (typeof g !== 'string' || !(GENRES as readonly string[]).includes(g)) throw new RequestError('invalid-argument', 'genres の値が違う');
    if (!genres.includes(g as Genre)) genres.push(g as Genre);
  }
  return { stationId, genres };
}

/** 案の週 (その週末の土曜、yyyy-MM-dd)。今週の分だけを受け付ける。 */
function weekId(v: unknown, thisWeek: string): string {
  if (typeof v !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(v)) throw new RequestError('invalid-argument', 'weekId の形が違う');
  if (v !== thisWeek) throw new RequestError('failed-precondition', '今週の案ではない');
  return v;
}

const SKIP_REASONS = ['far', 'notInMood', 'beenThere'] as const;

/** 別の案を見る: { weekId, reason }。理由は選ばなくてもよい (null)。 */
export function parseSkipRequest(data: unknown, thisWeek: string): { weekId: string; skip: Skip } {
  const r = record(data);
  const w = weekId(r.weekId, thisWeek);
  const reason = r.reason ?? null;
  if (reason !== null && !(SKIP_REASONS as readonly unknown[]).includes(reason)) throw new RequestError('invalid-argument', 'reason の値が違う');
  return { weekId: w, skip: { reason: reason as Skip['reason'] } };
}

/** この案で行く: { weekId }。 */
export function parseAcceptRequest(data: unknown, thisWeek: string): { weekId: string } {
  return { weekId: weekId(record(data).weekId, thisWeek) };
}

/** 予定に持たせる、案の 1 か所 (時刻つき)。アプリの Plan.stops と同じ形。 */
export interface PlanStop {
  startsAt: string;
  name: string;
  note: string | null;
  walkMinutes: number | null;
  isMain: boolean;
  lat: number;
  lng: number;
  placeId: string | null;
}

/**
 * 案から作る予定の ID。ペアと週から決める (二重に押されても、予定を 2 つ作らない)。
 * アプリの newId() と同じ形 (英小文字と数字 20 文字)。
 */
export function suggestionPlanId(pairId: string, weekId: string): string {
  return createHash('sha256').update(`suggestion:${pairId}:${weekId}`).digest('hex').slice(0, 20);
}

/**
 * 案から作る予定 (pairs/{pairId}/plans/{id})。名前は案のタイトル、3 か所を時刻つきで持ち、位置は主役の位置
 * (docs/DESIGN.md「週末の案」の「決めたこと」)。作った人は「この案で行く」を押した人 (相手に planAdded が届く)。
 * stops・lat・lng・suggestionId はサーバーだけが書く (firestore.rules の plans)。
 */
export function planFromSuggestion(doc: SuggestionDoc, uid: string, weekId: string): Record<string, unknown> {
  const main = doc.stops.find((s) => s.isMain) ?? doc.stops[0];
  const stops: PlanStop[] = doc.stops.map((s) => ({
    startsAt: s.startsAt,
    name: s.name,
    note: s.note,
    walkMinutes: s.walkMinutes,
    isMain: s.isMain,
    lat: s.lat,
    lng: s.lng,
    placeId: s.placeId,
  }));
  return {
    title: doc.title,
    date: doc.date,
    // 案の 1 か所目の時刻を、予定の開始時刻にする
    ...(doc.stops[0]?.startsAt ? { startTime: doc.stops[0].startsAt } : {}),
    createdBy: uid,
    // 主役が行きたい場所なら、その場所につなぐ
    placeIds: main?.placeId ? [main.placeId] : [],
    address: '',
    // 作った時刻と直した時刻はサーバーの時刻 (Admin SDK はルールを通らないので、ここで書く)
    createdAt: FieldValue.serverTimestamp(),
    updatedAt: FieldValue.serverTimestamp(),
    stops,
    lat: main?.lat ?? null,
    lng: main?.lng ?? null,
    suggestionId: weekId,
  };
}
