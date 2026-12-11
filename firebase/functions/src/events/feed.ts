// 都道府県のイベントの一覧 (eventFeeds/{regionId}) の作り方。Firestore を呼ばない純粋な関数だけにしてテストする (feed.test.ts)。
// 何を・なぜは docs/PRODUCT.md・docs/DESIGN.md の「イベント」。読み書きは functions.ts。
//
// events はアプリに読ませない (運営向けの項目 extracted・収集元などを含み、Firestore は項目ごとに読む権限を分けられない)。
// そこで、出してよいイベントの、出してよい項目だけを都道府県ごとの 1 つの文書に写す。アプリはこの文書を 1 回読むだけ。
import { addDays } from '../schedule.js';

/** イベントのジャンル。crawler (crawler/src/types.ts) と管理画面と同じ並び。 */
// 2026-12-11 に stage (観劇)・festival (祭り・マルシェ)・sports (スポーツ観戦) を足した。
export const GENRES = ['cafe', 'food', 'art', 'nature', 'shopping', 'workshop', 'music', 'stage', 'festival', 'sports'] as const;
export type Genre = (typeof GENRES)[number];

/** イベントを集めている都道府県。regionId は events・eventSources の regionId と同じ。 */
export const REGIONS: Record<string, { name: string; nameEn: string; timeZone: string }> = {
  tokyo: { name: '東京都', nameEn: 'Tokyo', timeZone: 'Asia/Tokyo' },
};

/**
 * 一覧に入れる月の数。今月・来月・再来月に開くもの (アプリの開催月の切り替え)。
 * 2026-12-11 に「今日から 14 日」から延ばした (ライブ・観劇は数か月前に決めるため)。
 */
export const FEED_MONTHS = 3;
/** 一覧に入れる数の上限 (1 つの文書は 1MiB まで。1 件は 1KB に届かない)。始まりが近いものから入れる。 */
export const MAX_FEED_EVENTS = 600;

/** 一覧に入れる最後の日 (再来月の末日)。 */
export function feedLastDay(today: string): string {
  const [y, m] = today.split('-').map(Number) as [number, number];
  // Date.UTC の月は 0 から。m + FEED_MONTHS - 1 か月目の 0 日目 = その前の月の末日
  return new Date(Date.UTC(y, m - 1 + FEED_MONTHS, 0)).toISOString().slice(0, 10);
}

/** 一覧の 1 件。アプリの EventFeedItem (app/lib/domain/events.dart) と同じ形。 */
export interface FeedEvent {
  id: string;
  title: string;
  genre: Genre | null;
  venueName: string;
  /** 会場の市区町村 (「江東区」)。 */
  area: string | null;
  startsOn: string;
  endsOn: string;
  closedDates: string[];
  hoursText: string | null;
  priceText: string | null;
  requiresReservation: boolean | null;
  /** 公式のページ (収集元のページ)。http・https だけ。 */
  url: string | null;
  lat: number | null;
  lng: number | null;
  /** 一覧にはじめて入った日。一覧をはじめて作ったときに入っていたものは null (新着にしない)。 */
  addedOn: string | null;
}

const YMD = /^\d{4}-\d{2}-\d{2}$/;

function text(v: unknown, max: number): string | null {
  return typeof v === 'string' && v.trim() !== '' ? v.trim().slice(0, max) : null;
}

function num(v: unknown): number | null {
  return typeof v === 'number' && Number.isFinite(v) ? v : null;
}

/** events/{id} の中身から、一覧に写す項目だけを取り出す。名前・会期がなければ null。 */
export function feedEvent(id: string, e: Record<string, unknown>): Omit<FeedEvent, 'addedOn'> | null {
  const title = text(e.title, 200);
  const startsOn = e.startsOn;
  const endsOn = e.endsOn;
  if (!title || typeof startsOn !== 'string' || !YMD.test(startsOn) || typeof endsOn !== 'string' || !YMD.test(endsOn)) return null;
  const url = text(e.sourceUrl, 2048) ?? text(e.ticketUrl, 2048);
  return {
    id,
    title,
    genre: typeof e.genre === 'string' && (GENRES as readonly string[]).includes(e.genre) ? (e.genre as Genre) : null,
    venueName: text(e.venueName, 200) ?? '',
    area: text(e.area, 40),
    startsOn,
    endsOn,
    closedDates: Array.isArray(e.closedDates) ? e.closedDates.filter((d): d is string => typeof d === 'string' && YMD.test(d)) : [],
    hoursText: text(e.hoursText, 200),
    priceText: text(e.priceText, 200),
    requiresReservation: typeof e.requiresReservation === 'boolean' ? e.requiresReservation : null,
    url: url && /^https?:\/\//.test(url) ? url : null,
    lat: num(e.lat),
    lng: num(e.lng),
  };
}

/**
 * 一覧を作る。今月から [FEED_MONTHS] か月のうちに開いていて、まだ終わっていないものを、
 * 始まりが近い順 (始まっているものは今日として、終わりが近い順) に [MAX_FEED_EVENTS] 件まで。
 * [previous] は前の一覧 (はじめてなら null)。前からあったものは入った日を引き継ぎ、新しく入ったものは今日にする。
 */
export function buildFeed(events: Omit<FeedEvent, 'addedOn'>[], previous: FeedEvent[] | null, today: string): FeedEvent[] {
  const last = feedLastDay(today);
  const before = new Map((previous ?? []).map((e) => [e.id, e.addedOn]));
  const from = (e: Pick<FeedEvent, 'startsOn'>) => (e.startsOn > today ? e.startsOn : today);
  return events
    .filter((e) => e.endsOn >= today && e.startsOn <= last && e.startsOn <= e.endsOn)
    .sort((a, b) => from(a).localeCompare(from(b)) || a.endsOn.localeCompare(b.endsOn) || a.id.localeCompare(b.id))
    .slice(0, MAX_FEED_EVENTS)
    .map((e) => ({ ...e, addedOn: before.has(e.id) ? (before.get(e.id) ?? null) : previous === null ? null : today }));
}

/** その日に開いているか (会期の中で、休みの日でない)。 */
export function openOn(e: Pick<FeedEvent, 'startsOn' | 'endsOn' | 'closedDates'>, day: string): boolean {
  return e.startsOn <= day && day <= e.endsOn && !e.closedDates.includes(day);
}

/** その週末の土曜。日曜は前日の土曜。 */
export function weekendSaturday(today: string): string {
  const weekday = new Date(`${today}T00:00:00Z`).getUTCDay(); // 0 は日曜
  return weekday === 0 ? addDays(today, -1) : addDays(today, 6 - weekday);
}

/** 今週末 (今日より前の日は除く) のどちらかの日に開いているイベント。 */
export function openThisWeekend<T extends Pick<FeedEvent, 'startsOn' | 'endsOn' | 'closedDates'>>(events: T[], today: string): T[] {
  const sat = weekendSaturday(today);
  const days = [sat, addDays(sat, 1)].filter((d) => d >= today);
  return events.filter((e) => days.some((d) => openOn(e, d)));
}
