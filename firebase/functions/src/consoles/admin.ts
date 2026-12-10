// 運営の管理画面 (admin/) が呼ぶ関数 adminConsole。画面は Firestore を直接読み書きせず、ここだけを呼ぶ。
// 決まりは docs/consoles.md、守りは docs/security.md。中身 (runAdminAction) は onCall の外に置き、エミュレーターで確かめる (admin.emulator.ts)。
import { getApps, initializeApp } from 'firebase-admin/app';
import { FieldPath, FieldValue, type DocumentData, type Firestore, getFirestore } from 'firebase-admin/firestore';
import { HttpsError, onCall, type CallableRequest } from 'firebase-functions/v2/https';
import { assertNotLimited, byUser, count } from '../limits.js';
import { ADMIN_CALLS_PER_USER } from '../rateLimit.js';
import { addDays, localYmd } from '../schedule.js';
import { GENRES, weekendSaturday } from '../events/feed.js';

const region = 'asia-northeast1';
const TIME_ZONE = 'Asia/Tokyo';

export class AdminError extends Error {
  constructor(
    readonly code: 'invalid-argument' | 'not-found' | 'failed-precondition',
    message: string,
  ) {
    super(message);
  }
}

const bad = (message: string) => new AdminError('invalid-argument', message);

// ---- 入力を確かめる (どれも、決まった形でなければ invalid-argument) ----

const ID = /^[A-Za-z0-9_-]{1,64}$/;
const YMD = /^\d{4}-\d{2}-\d{2}$/;
const STATUSES = ['pending', 'published', 'rejected'] as const;
type Status = (typeof STATUSES)[number];

function obj(data: unknown): Record<string, unknown> {
  if (typeof data !== 'object' || data === null || Array.isArray(data)) throw bad('入力の形が違う');
  return data as Record<string, unknown>;
}

function id(v: unknown, name = 'id'): string {
  if (typeof v !== 'string' || !ID.test(v)) throw bad(`${name} の形が違う`);
  return v;
}

function text(v: unknown, name: string, max: number, required = true): string | null {
  if (v === null || v === undefined || v === '') {
    if (required) throw bad(`${name} が要る`);
    return null;
  }
  if (typeof v !== 'string' || v.length > max) throw bad(`${name} は ${max} 文字まで`);
  return v.trim();
}

function ymd(v: unknown, name: string): string {
  if (typeof v !== 'string' || !YMD.test(v) || Number.isNaN(Date.parse(`${v}T00:00:00Z`))) throw bad(`${name} は YYYY-MM-DD`);
  return v;
}

function webUrl(v: unknown, name: string, required = true): string | null {
  const s = text(v, name, 2000, required);
  if (s === null) return null;
  let u: URL;
  try {
    u = new URL(s);
  } catch {
    throw bad(`${name} が URL でない`);
  }
  if (u.protocol !== 'https:' && u.protocol !== 'http:') throw bad(`${name} は http か https`);
  return u.href;
}

function bool(v: unknown, name: string): boolean {
  if (typeof v !== 'boolean') throw bad(`${name} は true か false`);
  return v;
}

/** イベントの直しの項目。書けるのは決まった項目だけ (状態・確認の時刻・取り出しの結果は書けない)。 */
export function parseEventChanges(raw: unknown): DocumentData {
  if (raw === undefined || raw === null) return {};
  const c = obj(raw);
  const out: DocumentData = {};
  for (const [key, v] of Object.entries(c)) {
    switch (key) {
      case 'title': out.title = text(v, 'title', 200); break;
      case 'venueName': out.venueName = text(v, 'venueName', 200); break;
      case 'genre':
        if (typeof v !== 'string' || !(GENRES as readonly string[]).includes(v)) throw bad('genre の値が違う');
        out.genre = v;
        break;
      case 'startsOn': out.startsOn = ymd(v, 'startsOn'); break;
      case 'endsOn': out.endsOn = ymd(v, 'endsOn'); break;
      case 'closedDates':
        if (!Array.isArray(v) || v.length > 400) throw bad('closedDates は日付の並び (400 まで)');
        out.closedDates = [...new Set(v.map((d) => ymd(d, 'closedDates')))].sort();
        break;
      case 'hoursText': out.hoursText = text(v, 'hoursText', 500, false); break;
      case 'priceText': out.priceText = text(v, 'priceText', 500, false); break;
      case 'priceYen':
        if (v !== null && (typeof v !== 'number' || !Number.isInteger(v) || v < 0 || v > 1_000_000)) throw bad('priceYen は 0 以上の整数');
        out.priceYen = v;
        break;
      case 'requiresReservation':
        if (v !== null && typeof v !== 'boolean') throw bad('requiresReservation は true・false・null');
        out.requiresReservation = v;
        break;
      case 'ticketUrl': out.ticketUrl = webUrl(v, 'ticketUrl', false); break;
      case 'sourceUrl': out.sourceUrl = webUrl(v, 'sourceUrl'); break;
      default:
        throw bad(`${key} は直せない`);
    }
  }
  return out;
}

/** 巡回先の直しの項目。足すのは crawler の seed:sources で (会場の施設と位置もいっしょに作るため)。 */
export function parseSourceChanges(c: Record<string, unknown>): DocumentData {
  const out: DocumentData = {
    name: text(c.name, 'name', 200),
    url: webUrl(c.url, 'url'),
    autoPublish: bool(c.autoPublish, 'autoPublish'),
    detailLinkSelector: text(c.detailLinkSelector, 'detailLinkSelector', 300, false),
    termsCheckedOn: c.termsCheckedOn === null || c.termsCheckedOn === undefined || c.termsCheckedOn === '' ? null : ymd(c.termsCheckedOn, 'termsCheckedOn'),
  };
  return out;
}

// ---- 返す形 ----

const str = (v: unknown): string | null => (typeof v === 'string' ? v : null);
const num = (v: unknown): number | null => (typeof v === 'number' ? v : null);
/** Firestore の時刻か ISO 8601 の文字列を、ISO 8601 にする。 */
function iso(v: unknown): string | null {
  if (typeof v === 'string') return v;
  if (v && typeof (v as { toDate?: unknown }).toDate === 'function') return (v as { toDate(): Date }).toDate().toISOString();
  return null;
}

export interface EventRow {
  id: string;
  title: string;
  venueName: string;
  genre: string;
  startsOn: string;
  endsOn: string;
  status: Status;
  cancelledAt: string | null;
  sourceName: string | null;
  sourceUrl: string | null;
}

function eventRow(id: string, e: DocumentData, sourceNames: Map<string, string>): EventRow {
  return {
    id,
    title: String(e.title ?? ''),
    venueName: String(e.venueName ?? ''),
    genre: String(e.genre ?? ''),
    startsOn: String(e.startsOn ?? ''),
    endsOn: String(e.endsOn ?? ''),
    status: (STATUSES as readonly string[]).includes(e.status) ? e.status : 'pending',
    cancelledAt: iso(e.cancelledAt),
    sourceName: typeof e.sourceId === 'string' ? sourceNames.get(e.sourceId) ?? null : null,
    sourceUrl: str(e.sourceUrl),
  };
}

async function sourceNames(fs: Firestore): Promise<Map<string, string>> {
  const snap = await fs.collection('eventSources').select('name').get();
  return new Map(snap.docs.map((d) => [d.id, String(d.get('name') ?? '')]));
}

/** イベントの一覧の 1 回に出す数。 */
export const EVENTS_PAGE = 100;
/** 言葉で探すとき、1 回に読む数の上限 (言葉は DB で絞れないので、読んでから絞る)。 */
const EVENTS_SCAN = 1000;

/** 続きを読むための印 (終わりの日と ID)。 */
interface Cursor {
  endsOn: string;
  id: string;
}

function parseCursor(v: unknown): Cursor {
  const c = obj(v);
  if (typeof c.endsOn !== 'string' || c.endsOn.length > 10) throw bad('cursor の値が違う');
  return { endsOn: c.endsOn, id: id(c.id) };
}

/**
 * 終わっていないイベントを、終わりが近い順に [EVENTS_PAGE] 件まで。状態は DB で絞り、言葉 (タイトルか会場名の部分一致) は
 * 読んでから絞る。続きがあれば next に印を返す (次はその続きから読む)。全部は読まない。
 */
async function eventsPage(fs: Firestore, today: string, status: Status | null, query: string | null, after: Cursor | null) {
  let q = fs.collection('events').where('endsOn', '>=', today);
  if (status !== null) q = q.where('status', '==', status);
  q = q.orderBy('endsOn').orderBy(FieldPath.documentId());
  const docs: FirebaseFirestore.QueryDocumentSnapshot[] = [];
  let cursor = after;
  let scanned = 0;
  const batch = query === null ? EVENTS_PAGE : 200;
  while (docs.length < EVENTS_PAGE && scanned < EVENTS_SCAN) {
    const snap = await (cursor ? q.startAfter(cursor.endsOn, cursor.id) : q).limit(batch).get();
    scanned += snap.size;
    for (const d of snap.docs) {
      cursor = { endsOn: String(d.get('endsOn') ?? ''), id: d.id };
      if (query === null || matches(d.data(), query)) docs.push(d);
      if (docs.length === EVENTS_PAGE) return { docs, next: cursor };
    }
    if (snap.size < batch) return { docs, next: null };
  }
  // 言葉で探していて、読む上限に来た。ここまでの分と、続きの印を返す
  return { docs, next: cursor };
}

function matches(e: Record<string, unknown>, query: string): boolean {
  return String(e.title ?? '').toLowerCase().includes(query) || String(e.venueName ?? '').toLowerCase().includes(query);
}

/** 終わっていないイベント (終わりの日が今日より前のものは出さない)。 */
async function upcomingEvents(fs: Firestore, today: string) {
  return (await fs.collection('events').where('endsOn', '>=', today).get()).docs;
}

// ---- 中身 ----

export interface Context {
  email: string | null;
  /** 日本時間の今日 (YYYY-MM-DD)。 */
  today: string;
  now: Date;
}

export async function runAdminAction(fs: Firestore, data: unknown, ctx: Context): Promise<unknown> {
  const input = obj(data);
  switch (input.action) {
    case 'whoami':
      return { email: ctx.email };

    case 'reviewQueue': {
      const sat = weekendSaturday(ctx.today);
      const sun = addDays(sat, 1);
      const [snap, names] = await Promise.all([fs.collection('events').where('status', '==', 'pending').get(), sourceNames(fs)]);
      const rows = snap.docs
        .filter((d) => String(d.get('endsOn') ?? '') >= ctx.today)
        .map((d) => {
          const row = eventRow(d.id, d.data(), names);
          return { ...row, isThisWeekend: row.startsOn <= sun && row.endsOn >= sat };
        });
      rows.sort((a, b) => Number(b.isThisWeekend) - Number(a.isThisWeekend) || a.startsOn.localeCompare(b.startsOn) || a.id.localeCompare(b.id));
      return rows;
    }

    case 'events': {
      const status = input.status === undefined || input.status === null || input.status === '' ? null : input.status;
      if (status !== null && !(STATUSES as readonly unknown[]).includes(status)) throw bad('status の値が違う');
      const query = text(input.query, 'query', 100, false)?.toLowerCase() ?? null;
      const after = input.cursor === undefined || input.cursor === null ? null : parseCursor(input.cursor);
      const [page, names] = await Promise.all([eventsPage(fs, ctx.today, status as Status | null, query, after), sourceNames(fs)]);
      return { events: page.docs.map((d) => eventRow(d.id, d.data(), names)), next: page.next };
    }

    case 'event': {
      const eventId = id(input.id);
      const snap = await fs.doc(`events/${eventId}`).get();
      if (!snap.exists) throw new AdminError('not-found', 'イベントがない');
      const e = snap.data()!;
      const source = typeof e.sourceId === 'string' ? (await fs.doc(`eventSources/${e.sourceId}`).get()).data() : undefined;
      return {
        ...eventRow(snap.id, e, new Map(source ? [[e.sourceId as string, String(source.name)]] : [])),
        closedDates: Array.isArray(e.closedDates) ? e.closedDates.filter((d: unknown) => typeof d === 'string') : [],
        hoursText: str(e.hoursText),
        priceText: str(e.priceText),
        priceYen: num(e.priceYen),
        requiresReservation: typeof e.requiresReservation === 'boolean' ? e.requiresReservation : null,
        ticketUrl: str(e.ticketUrl),
        reviewedAt: iso(e.reviewedAt),
        lastSeenAt: iso(e.lastSeenAt),
        lastVerifiedAt: iso(e.lastVerifiedAt),
        extracted: e.extracted ?? null,
        source: source ? { id: e.sourceId, name: String(source.name), url: String(source.url) } : null,
      };
    }

    case 'reviewEvent': {
      const eventId = id(input.id);
      if (!(STATUSES as readonly unknown[]).includes(input.status)) throw bad('status の値が違う');
      const status = input.status as Status;
      const changes = parseEventChanges(input.changes);
      const ref = fs.doc(`events/${eventId}`);
      await fs.runTransaction(async (tx) => {
        const before = (await tx.get(ref)).data();
        if (!before) throw new AdminError('not-found', 'イベントがない');
        const startsOn = changes.startsOn ?? before.startsOn;
        const endsOn = changes.endsOn ?? before.endsOn;
        if (typeof startsOn === 'string' && typeof endsOn === 'string' && endsOn < startsOn) throw bad('終わりの日が始まりの日より前');
        // 確認した時刻を付けると、次の巡回で同じ値なら確認待ちに戻さない (crawler の requiresReview)
        tx.update(ref, { ...changes, status, reviewedAt: status === 'pending' ? null : ctx.now.toISOString(), updatedAt: FieldValue.serverTimestamp() });
      });
      return { ok: true };
    }

    case 'sources': {
      const [snap, events] = await Promise.all([fs.collection('eventSources').get(), upcomingEvents(fs, ctx.today)]);
      const counts = new Map<string, { published: number; pending: number }>();
      for (const e of events) {
        const sid = e.get('sourceId');
        if (typeof sid !== 'string' || e.get('cancelledAt') != null) continue;
        const c = counts.get(sid) ?? { published: 0, pending: 0 };
        if (e.get('status') === 'published') c.published++;
        if (e.get('status') === 'pending') c.pending++;
        counts.set(sid, c);
      }
      const rows = snap.docs.map((d) => {
        const s = d.data();
        return {
          id: d.id,
          regionId: String(s.regionId ?? ''),
          name: String(s.name ?? ''),
          url: String(s.url ?? ''),
          isActive: s.isActive === true,
          termsCheckedOn: str(s.termsCheckedOn),
          detailLinkSelector: str(s.detailLinkSelector),
          autoPublish: s.autoPublish === true,
          lastCrawledAt: iso(s.lastCrawledAt),
          lastSuccessAt: iso(s.lastSuccessAt),
          consecutiveFailures: num(s.consecutiveFailures) ?? 0,
          lastEventCount: num(s.lastEventCount),
          upcomingEvents: counts.get(d.id)?.published ?? 0,
          pendingEvents: counts.get(d.id)?.pending ?? 0,
        };
      });
      rows.sort((a, b) => Number(b.isActive) - Number(a.isActive) || b.consecutiveFailures - a.consecutiveFailures || a.name.localeCompare(b.name, 'ja'));
      return rows;
    }

    case 'saveSource': {
      const sourceId = id(input.id);
      const changes = parseSourceChanges(input);
      const ref = fs.doc(`eventSources/${sourceId}`);
      await fs.runTransaction(async (tx) => {
        const before = (await tx.get(ref)).data();
        if (!before) throw new AdminError('not-found', '巡回先がない');
        // 規約を確かめた日を消したら、巡回も止める (確かめていないサイトを巡回させない)
        const stop = before.isActive === true && changes.termsCheckedOn === null ? { isActive: false } : {};
        tx.update(ref, { ...changes, ...stop, updatedAt: FieldValue.serverTimestamp() });
      });
      return { ok: true };
    }

    case 'setSourceActive': {
      const sourceId = id(input.id);
      const active = bool(input.active, 'active');
      const ref = fs.doc(`eventSources/${sourceId}`);
      await fs.runTransaction(async (tx) => {
        const before = (await tx.get(ref)).data();
        if (!before) throw new AdminError('not-found', '巡回先がない');
        if (active && typeof before.termsCheckedOn !== 'string') {
          throw new AdminError('failed-precondition', '規約を確かめた日がないと、巡回を始められない');
        }
        tx.update(ref, { isActive: active, updatedAt: FieldValue.serverTimestamp() });
      });
      return { ok: true };
    }

    case 'takeDownSource': {
      const sourceId = id(input.id);
      const ref = fs.doc(`eventSources/${sourceId}`);
      if (!(await ref.get()).exists) throw new AdminError('not-found', '巡回先がない');
      await ref.update({ isActive: false, takenDownAt: ctx.now.toISOString(), updatedAt: FieldValue.serverTimestamp() });
      const events = await fs.collection('events').where('sourceId', '==', sourceId).get();
      const open = events.docs.filter((d) => String(d.get('endsOn') ?? '') >= ctx.today && d.get('status') !== 'rejected');
      const writer = fs.bulkWriter();
      for (const d of open) void writer.update(d.ref, { status: 'rejected', reviewedAt: ctx.now.toISOString(), updatedAt: FieldValue.serverTimestamp() });
      await writer.close();
      return { rejected: open.length };
    }

    case 'crawlRuns': {
      const snap = await fs.collection('crawlRuns').orderBy('startedAt', 'desc').limit(30).get();
      return snap.docs.map((d) => {
        const r = d.data();
        return {
          id: d.id,
          kind: String(r.kind ?? ''),
          startedAt: iso(r.startedAt),
          finishedAt: iso(r.finishedAt),
          pagesFetched: num(r.pagesFetched) ?? 0,
          pagesChanged: num(r.pagesChanged) ?? 0,
          eventsExtracted: num(r.eventsExtracted) ?? 0,
          failures: num(r.failures) ?? 0,
          errors: (Array.isArray(r.errors) ? r.errors : []).slice(0, 50).map((e: Record<string, unknown>) => ({
            where: String(e?.where ?? ''),
            message: String(e?.message ?? ''),
          })),
        };
      });
    }

    case 'weeklyMetrics': {
      const weeks = input.weeks === undefined ? 8 : input.weeks;
      if (typeof weeks !== 'number' || !Number.isInteger(weeks) || weeks < 1 || weeks > 26) throw bad('weeks は 1〜26');
      return weeklyMetrics(fs, weekendSaturday(ctx.today), weeks);
    }

    default:
      throw bad('action の値が違う');
  }
}

export interface WeekMetric {
  /** 週の土曜 (週は月曜から日曜)。 */
  weekOf: string;
  /** その週に、イベントから行きたいに入れた数。 */
  eventSaves: number;
  /** その週に、イベントから行きたいに入れたペアの数。 */
  pairsSaving: number;
  /** そのうち、いま予定に入っている数。 */
  savesPlanned: number;
  /** そのうち、いま思い出に入っている数。 */
  savesVisited: number;
}

/**
 * 週ごとの数字。イベントから入れた行きたい場所 (eventId のある places) を、作った週ごとに数え、
 * 予定・思い出につながったかを見る。どのペアかは返さない。
 * 索引は places の createdAt (コレクショングループ。firestore.indexes.json の fieldOverrides)。
 */
export async function weeklyMetrics(fs: Firestore, thisSaturday: string, weeks: number): Promise<WeekMetric[]> {
  const out: WeekMetric[] = [];
  for (let i = 0; i < weeks; i++) {
    const weekOf = addDays(thisSaturday, -7 * i);
    const from = new Date(`${addDays(weekOf, -5)}T00:00:00+09:00`);
    const to = new Date(`${addDays(weekOf, 2)}T00:00:00+09:00`);
    const snap = await fs.collectionGroup('places').where('createdAt', '>=', from).where('createdAt', '<', to).select('eventId').get();
    const saved = snap.docs.filter((d) => typeof d.get('eventId') === 'string' && d.ref.parent.parent?.parent.id === 'pairs');
    const linked = await Promise.all(
      saved.map(async (d) => {
        const pair = d.ref.parent.parent!;
        const [plans, memories] = await Promise.all([
          pair.collection('plans').where('placeIds', 'array-contains', d.id).limit(1).get(),
          pair.collection('memories').where('placeIds', 'array-contains', d.id).limit(1).get(),
        ]);
        return { planned: !plans.empty, visited: !memories.empty };
      }),
    );
    out.push({
      weekOf,
      eventSaves: saved.length,
      pairsSaving: new Set(saved.map((d) => d.ref.parent.parent!.id)).size,
      savesPlanned: linked.filter((l) => l.planned).length,
      savesVisited: linked.filter((l) => l.visited).length,
    });
  }
  return out;
}

// ---- 入口 ----

function db(): Firestore {
  if (getApps().length === 0) initializeApp();
  return getFirestore();
}

/**
 * 運営か。Authentication のカスタムクレーム admin (本人には付けられない。setAdmin.ts で運営が付ける) と、
 * 確かめ済みのメールアドレスの両方を見る。
 */
export function isAdmin(request: Pick<CallableRequest, 'auth'>): boolean {
  const token = request.auth?.token;
  return token?.admin === true && token?.email_verified === true;
}

/**
 * 管理画面の入口。入力: { action, ... } (docs/consoles.md)。App Check は求めない (Web の管理画面は登録していない)。
 * 守りは役割の確認と、呼べる回数。
 */
export const adminConsole = onCall({ region, maxInstances: 5 }, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError('unauthenticated', 'ログインが要る');
  if (!isAdmin(request)) throw new HttpsError('permission-denied', '運営のアカウントでない');
  const subjects = [byUser(uid, ADMIN_CALLS_PER_USER)];
  await assertNotLimited('adminCalls', subjects);
  await count('adminCalls', subjects);
  const now = new Date();
  try {
    return await runAdminAction(db(), request.data, { email: str(request.auth?.token.email), today: localYmd(now, TIME_ZONE), now });
  } catch (e) {
    if (e instanceof AdminError) throw new HttpsError(e.code, e.message);
    throw e;
  }
});
