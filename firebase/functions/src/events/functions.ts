// 都道府県のイベントの一覧を作る定期実行と、木曜の夜の「今週末のイベント」の知らせ。
// 中身 (rebuildFeeds・runWeekendNotice) は onSchedule の外に置き、エミュレーターで確かめる (functions.emulator.ts)。
// 決まりは docs/DESIGN.md の「イベント」、守りは docs/security.md。
//
// 置き場所 (firestore.rules):
//   eventFeeds/{regionId}   { regionId, name, nameEn, updatedAt, events: FeedEvent[] }  書くのはここだけ。ログインした人は読める
//   pairs/{pairId}.eventRegion  ペアが選んだ都道府県 (regionId)。アプリが書く (ペアの人だけ。eventFeeds にある regionId だけ)
import { getApps, initializeApp } from 'firebase-admin/app';
import { FieldValue, type Firestore, getFirestore } from 'firebase-admin/firestore';
import { logger } from 'firebase-functions';
import { onSchedule } from 'firebase-functions/v2/scheduler';
import { sendNow } from '../notifications.js';
import { parseSettings, routeFor, wants, type MessageVars } from '../notify.js';
import { localYmd } from '../schedule.js';
import { buildFeed, feedEvent, openThisWeekend, REGIONS, type FeedEvent } from './feed.js';
import { usableEvent } from './usable.js';

const region = 'asia-northeast1';
const TIME_ZONE = 'Asia/Tokyo';

function db(): Firestore {
  if (getApps().length === 0) initializeApp();
  return getFirestore();
}

/**
 * 毎時 30 分 (巡回は 2 週に 1 回の木曜 3:17、運営の公開はいつでも) に、都道府県ごとの一覧を作り直す。
 * 中身が変わらなければ書かない (アプリに同じものを流し直さない)。
 */
export const buildEventFeeds = onSchedule(
  { schedule: '30 * * * *', timeZone: TIME_ZONE, region, timeoutSeconds: 300 },
  async () => {
    const tally = await rebuildFeeds(db(), new Date());
    logger.info('イベントの一覧を作った', tally);
  },
);

/** 都道府県ごとに一覧を作り直す。都道府県 → 一覧に入れた数を返す。 */
export async function rebuildFeeds(fs: Firestore, now: Date): Promise<Record<string, number>> {
  const tally: Record<string, number> = {};
  for (const [regionId, r] of Object.entries(REGIONS)) {
    const today = localYmd(now, r.timeZone);
    const ref = fs.doc(`eventFeeds/${regionId}`);
    // 終わったイベントは消さずに残るので、終わっていないものだけを読む (索引は events の regionId・status・endsOn)
    const [eventsSnap, sourcesSnap, prevSnap] = await Promise.all([
      fs.collection('events').where('regionId', '==', regionId).where('status', '==', 'published').where('endsOn', '>=', today).get(),
      fs.collection('eventSources').where('regionId', '==', regionId).select('lastSuccessAt').get(),
      ref.get(),
    ]);
    const lastSuccess = new Map(sourcesSnap.docs.map((d) => [d.id, d.get('lastSuccessAt') as unknown]));
    const events = eventsSnap.docs
      .filter((d) => usableEvent(d.data(), lastSuccess, now))
      .flatMap((d) => feedEvent(d.id, d.data()) ?? []);
    const previous = prevSnap.exists ? ((prevSnap.get('events') as FeedEvent[] | undefined) ?? []) : null;
    const feed = buildFeed(events, previous, today);
    tally[regionId] = feed.length;
    if (previous !== null && JSON.stringify(previous) === JSON.stringify(feed)) continue;
    await ref.set({ regionId, name: r.name, nameEn: r.nameEn, updatedAt: FieldValue.serverTimestamp(), events: feed });
  }
  return tally;
}

/**
 * 木曜の 20 時 (東京) に、都道府県を選んでいるペアの人へ「今週末のイベント」を知らせる (weekendEvents)。
 * 今週末に開いているイベントがない都道府県には送らない。ペアごとに try で囲み、1 つの失敗でほかを止めない。
 */
export const sendWeekendEvents = onSchedule(
  { schedule: '0 20 * * 4', timeZone: TIME_ZONE, region, timeoutSeconds: 540 },
  async () => {
    const tally = await runWeekendNotice(db(), new Date(), sendNow);
    logger.info('今週末のイベントを知らせた', tally);
  },
);

type Send = (uid: string, kind: 'weekendEvents', vars: MessageVars, route: string, settingsRaw?: unknown) => Promise<void>;

/** 都道府県ごとに、今週末に開いているイベントの数を、その都道府県を選んだペアの人に送る。都道府県 → 送った人数。 */
export async function runWeekendNotice(fs: Firestore, now: Date, send: Send): Promise<Record<string, number>> {
  const tally: Record<string, number> = {};
  for (const [regionId, r] of Object.entries(REGIONS)) {
    tally[regionId] = 0;
    const feed = await fs.doc(`eventFeeds/${regionId}`).get();
    const count = openThisWeekend((feed.get('events') as FeedEvent[] | undefined) ?? [], localYmd(now, r.timeZone)).length;
    if (count === 0) continue;
    const pairs = await fs.collection('pairs').where('eventRegion', '==', regionId).get();
    for (const p of pairs.docs) {
      if (p.get('unpairedAt') != null) continue;
      try {
        const members = ((p.get('members') as unknown[] | undefined) ?? []).filter((m): m is string => typeof m === 'string').slice(0, 2);
        for (const uid of members) {
          const raw = (await fs.doc(`users/${uid}`).get()).get('notifications');
          if (!wants('weekendEvents', parseSettings(raw))) continue;
          await send(uid, 'weekendEvents', { partner: '', region: r.name, regionEn: r.nameEn, count }, routeFor('weekendEvents', {}), raw);
          tally[regionId]++;
        }
      } catch (e) {
        logger.error('今週末のイベントを知らせられなかった', { error: String(e) });
      }
    }
  }
  return tally;
}
