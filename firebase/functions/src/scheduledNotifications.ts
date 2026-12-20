// 時刻で送る通知 (毎時)。各自の時間帯で 9 時・20 時になった人に、その日の通知を送る。何を送るかは schedule.ts で決める。
// 9 時・20 時の人がいないペアは読まない。
import { getApps, initializeApp } from 'firebase-admin/app';
import { FieldValue, type Firestore, getFirestore, type QueryDocumentSnapshot, Timestamp } from 'firebase-admin/firestore';
import { logger } from 'firebase-functions';
import { onDocumentWritten } from 'firebase-functions/v2/firestore';
import { onSchedule } from 'firebase-functions/v2/scheduler';
import { localHour, parseSettings, wants } from './notify.js';
import { sendNow } from './notifications.js';
import { EVENING_HOUR, localYmd, MORNING_HOUR, scheduledFor, type PairSnapshot, type SpecialDayDoc } from './schedule.js';

// 全部のペア・全員の設定は読まない (2026-12-03)。いま 9 時・20 時の時間帯 (dueTimeZones) の人だけを users から探し、
// その人が入っているペアだけを読む。時間帯の一覧は、通知の設定を書いたときに trackNotificationZone が足す。
// 時間の上限は既定 (60 秒) より長くする。ペアごとに try で囲み、1 つのペアで失敗してもほかのペアは続ける
export const sendScheduledNotifications = onSchedule({ schedule: 'every 1 hours', region: 'asia-northeast1', timeoutSeconds: 540 }, async () => {
  if (getApps().length === 0) initializeApp();
  const sent = await runScheduled(getFirestore(), new Date(), sendNow);
  logger.info('時刻の通知を送った', { sent });
});

type Send = typeof sendNow;

/** 通知の設定を書いた人の時間帯の一覧 (サーバーだけが読み書きする。ルールにないのでアプリからは読めない)。 */
export const ZONES_DOC = 'meta/notificationZones';

/** 一覧に入れる時間帯の数の上限。IANA の名前は 600 ほどなので、[isCanonicalTimeZone] を通るものだけならここまで届かない。 */
export const MAX_ZONES = 1000;

/** Intl が知っている IANA の時間帯の名前 (地域/都市の形。別名の Asia/Calcutta なども入る) と UTC。 */
const KNOWN_ZONES = new Set([...Intl.supportedValuesOf('timeZone'), 'UTC']);

/**
 * 一覧に入れてよい時間帯の名前か。IANA の名前の一覧にあるものだけ (600 ほど) を受け付ける。
 * `asia/tokyo` のような表記の揺れ、`+05:30` のような時差の表記 (Intl は読めるが、数千とおり作れる) は断る。
 */
export function isCanonicalTimeZone(tz: string): boolean {
  return KNOWN_ZONES.has(tz);
}

/** [zones] のうち、[now] にその土地で 9 時・20 時のもの。時間帯として読めないものは除く。 */
export function dueTimeZones(zones: readonly string[], now: Date): string[] {
  return zones.filter((tz) => {
    try {
      const h = localHour(now, tz);
      return h === MORNING_HOUR || h === EVENING_HOUR;
    } catch {
      return false;
    }
  });
}

/** Firestore の in は 30 個までなので分ける。 */
export function chunks<T>(xs: readonly T[], size = 30): T[][] {
  const out: T[][] = [];
  for (let i = 0; i < xs.length; i += size) out.push(xs.slice(i, i + size));
  return out;
}

interface Due {
  uid: string;
  raw: unknown;
  settings: ReturnType<typeof parseSettings>;
  hour: number;
}

function memberIds(v: unknown): string[] {
  return Array.isArray(v) ? v.filter((m): m is string => typeof m === 'string').slice(0, 2) : [];
}

/** いま 9 時・20 時の人に、その人のペアの時刻の通知を送る。送った数を返す。 */
export async function runScheduled(fs: Firestore, now: Date, send: Send): Promise<number> {
  const zones = (await fs.doc(ZONES_DOC).get()).get('zones');
  const due = dueTimeZones(Array.isArray(zones) ? zones.filter((z): z is string => typeof z === 'string') : [], now);
  // いま 9 時・20 時の人 (uid → 設定)
  const people = new Map<string, Due>();
  for (const part of chunks(due)) {
    const snap = await fs.collection('users').where('notifications.timeZone', 'in', part).get();
    for (const u of snap.docs) {
      const raw = u.get('notifications');
      const settings = parseSettings(raw);
      const hour = localHour(now, settings.timeZone);
      if (hour === MORNING_HOUR || hour === EVENING_HOUR) people.set(u.id, { uid: u.id, raw, settings, hour });
    }
  }
  // その人が入っているペア。解除したペアも (削除の予告を送るため)。users の pairId は抜けると消えるので、members で探す
  const pairs = new Map<string, QueryDocumentSnapshot>();
  for (const uid of people.keys()) {
    const snap = await fs.collection('pairs').where('members', 'array-contains', uid).get();
    for (const p of snap.docs) pairs.set(p.id, p);
  }
  let sent = 0;
  for (const p of pairs.values()) {
    try {
      const forPair = memberIds(p.get('members')).flatMap((m) => people.get(m) ?? []);
      sent += await sendForPair(p, forPair, now, send);
    } catch (e) {
      logger.error('ペアの時刻の通知を送れなかった', { error: String(e) });
    }
  }
  return sent;
}

/** 1 つのペアの、いま 9 時・20 時の人 ([due]) に送る。送った数を返す。 */
async function sendForPair(p: QueryDocumentSnapshot, due: Due[], now: Date, send: Send): Promise<number> {
  if (due.length === 0) return 0;
  let sent = 0;
  const d = p.data();
  const members = memberIds(d.members);

  const [plans, memories, specialDays] = await Promise.all(
    ['plans', 'memories', 'specialDays'].map((c) => p.ref.collection(c).get()),
  );
  const unpairedAt = d.unpairedAt instanceof Timestamp ? d.unpairedAt.toDate() : null;
  const snapshot: PairSnapshot = {
    members,
    names: (d.names ?? {}) as Record<string, string>,
    startedOn: typeof d.startedOn === 'string' && d.startedOn ? d.startedOn : null,
    unpairedAt,
    plans: plans.docs.map((x) => ({
      id: x.id,
      title: String(x.get('title') ?? ''),
      date: String(x.get('date') ?? ''),
      endDate: String(x.get('endDate') ?? ''),
      startTime: typeof x.get('startTime') === 'string' ? (x.get('startTime') as string) : null,
      skipped: x.get('skipped') === true,
      owner: typeof x.get('owner') === 'string' ? (x.get('owner') as string) : null,
    })),
    memories: memories.docs.map((x) => ({
      id: x.id,
      title: String(x.get('title') ?? ''),
      date: String(x.get('date') ?? ''),
      planId: typeof x.get('planId') === 'string' ? (x.get('planId') as string) : null,
    })),
    specialDays: specialDays.docs.map(
      (x): SpecialDayDoc => ({
        kind: x.get('kind') === 'birthday' ? 'birthday' : 'other',
        title: String(x.get('title') ?? ''),
        date: String(x.get('date') ?? ''),
        createdBy: String(x.get('createdBy') ?? ''),
        yearly: x.get('kind') === 'birthday' || x.get('yearly') !== false,
      }),
    ),
  };
  for (const { uid, raw, settings, hour } of due) {
    const items = scheduledFor(uid, snapshot, {
      hour,
      today: localYmd(now, settings.timeZone),
      lang: settings.lang,
      timeZone: settings.timeZone,
    });
    for (const it of items) {
      if (!wants(it.kind, settings)) continue;
      await send(uid, it.kind, it.vars, it.route, raw);
      sent++;
    }
  }
  return sent;
}

/**
 * 通知の設定 (users/{uid}.notifications) を書いたら、その時間帯が一覧 (ZONES_DOC) になければ足す。
 * 毎時の通知は、この一覧から「いま 9 時・20 時の時間帯」を選び、その人だけを読む。一覧から消すことはしない
 * (だれも使わなくなった時間帯が残っても、その時間帯の人を探す問い合わせが 1 日に 2 回増えるだけ)。
 */
export const trackNotificationZone = onDocumentWritten({ document: 'users/{uid}', region: 'asia-northeast1' }, async (event) => {
  const after = event.data?.after.get('notifications.timeZone');
  // 時間帯の名前は本人が書ける値。表記の揺れや時差の表記で一覧を増やせないよう、IANA の名前だけを足す
  if (typeof after !== 'string' || !isCanonicalTimeZone(after)) return;
  if (getApps().length === 0) initializeApp();
  const ref = getFirestore().doc(ZONES_DOC);
  // 時間帯が変わったときだけでなく、一覧にまだないときも足す (一覧ができる前に設定を書いた人も、次に書いたときに入る)
  const zones = (await ref.get()).get('zones');
  if (Array.isArray(zones) && (zones.includes(after) || zones.length >= MAX_ZONES)) return;
  await ref.set({ zones: FieldValue.arrayUnion(after) }, { merge: true });
});
