// 時刻で送る通知 (毎時)。各自の時間帯で 9 時・20 時になった人に、その日の通知を送る。何を送るかは schedule.ts で決める。
// 9 時・20 時の人がいないペアは、中身 (予定・思い出・記念日) を読まない。
import { getApps, initializeApp } from 'firebase-admin/app';
import { type Firestore, getFirestore, type QueryDocumentSnapshot, Timestamp } from 'firebase-admin/firestore';
import { logger } from 'firebase-functions';
import { onSchedule } from 'firebase-functions/v2/scheduler';
import { localHour, parseSettings, wants } from './notify.js';
import { sendNow } from './notifications.js';
import { EVENING_HOUR, localYmd, MORNING_HOUR, scheduledFor, type PairSnapshot, type SpecialDayDoc } from './schedule.js';

// 時間の上限は既定 (60 秒) より長くする。ペアごとに try で囲み、1 つのペアで失敗してもほかのペアは続ける
export const sendScheduledNotifications = onSchedule({ schedule: 'every 1 hours', region: 'asia-northeast1', timeoutSeconds: 540 }, async () => {
  if (getApps().length === 0) initializeApp();
  const fs = getFirestore();
  const now = new Date();
  const pairs = await fs.collection('pairs').get();
  let sent = 0;
  for (const p of pairs.docs) {
    try {
      sent += await sendForPair(fs, p, now);
    } catch (e) {
      logger.error('ペアの時刻の通知を送れなかった', { error: String(e) });
    }
  }
  logger.info('時刻の通知を送った', { sent });
});

/** 1 つのペアの、いま 9 時・20 時の人に送る。送った数を返す。 */
async function sendForPair(fs: Firestore, p: QueryDocumentSnapshot, now: Date): Promise<number> {
  let sent = 0;
  const d = p.data();
  const members = Array.isArray(d.members) ? d.members.filter((m): m is string => typeof m === 'string') : [];
  // 各自の設定を読み、いまが 9 時・20 時の人だけを残す
  const due = [];
  for (const uid of members.slice(0, 2)) {
    const raw = (await fs.doc(`users/${uid}`).get()).get('notifications');
    const settings = parseSettings(raw);
    const hour = localHour(now, settings.timeZone);
    if (hour === MORNING_HOUR || hour === EVENING_HOUR) due.push({ uid, raw, settings, hour });
  }
  if (due.length === 0) return 0;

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
      startTime: typeof x.get('startTime') === 'string' ? (x.get('startTime') as string) : null,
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
      await sendNow(uid, it.kind, it.vars, it.route, raw);
      sent++;
    }
  }
  return sent;
}
