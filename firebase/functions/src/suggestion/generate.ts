// ペアの今週末の案を 1 つ作って保存する。木曜の定期実行 (scheduled.ts) と、アプリから呼ぶ関数 (functions.ts) が使う。
// odekake の plan_context (SQL) と create_plan、generate.ts を Firestore に置き換えたもの。
//
// 置き場所 (firestore.rules・docs/security.md):
//   stations/{id}                  { name, kana, regionId, lat, lng }                   書くのはサーバーだけ。ログインした人は読める (駅を選ぶため)
//   spots/{id}                     { regionId, name, genre, lat, lng, isTrending, area }  書くのはサーバーだけ。アプリは読めない (運営が登録した店)
//   events/{id}                    { regionId, status, title, genre, spotId, venueName, startsOn, endsOn,
//                                    closedDates, priceYen, requiresReservation, lat, lng, area }  同上。status が published のものだけ使う
//   weather/{regionId}_{yyyy-MM-dd} { summary, precipitationProbability }               同上
//   pairs/{pairId}.weekend         { active, stationId, stationName, stationLat, stationLng, genres: { uid: Genre[] } }  週末の案の設定。書くのはサーバーだけ
//   pairs/{pairId}/suggestions/{その週末の土曜}  下の SuggestionDoc。書くのはサーバーだけ。ペアの 2 人が読める
import type { Firestore, QueryDocumentSnapshot } from 'firebase-admin/firestore';
import { FieldPath, FieldValue, Timestamp } from 'firebase-admin/firestore';
import {
  addDays,
  composeSuggestion,
  distanceMeters,
  freeWeekendDays,
  GENRES,
  MAX_DISTANCE_M,
  weekendSaturday,
  type DraftStop,
  type EventCandidate,
  type Genre,
  type PlaceCandidate,
  type SpotCandidate,
  type StopGenre,
  type Weather,
} from './compose.js';
import { writeCopy, type CopyWriter } from './copy.js';

/** 1 週に、別の案を見られる回数 (docs/PRODUCT.md「週末の案」)。 */
export const MAX_SKIPS_PER_WEEK = 5;
/** 最近この日数のうちに予定にした・案に入れて決めた場所は出さない。 */
const RECENT_DAYS = 56;

export interface SuggestionDoc {
  date: string;
  title: string;
  reasons: string[];
  budgetText: string | null;
  weatherSummary: string | null;
  stops: Omit<DraftStop, 'genre'>[];
  status: 'proposed' | 'accepted';
  skipCount: number;
  /** この週に出した案の場所 (別の案で同じものを出さないため)。`event:` `place:` `spot:` の付いた ID。 */
  shownIds: string[];
}

export type GenerateResult =
  | { kind: 'created' | 'existing'; id: string; doc: SuggestionDoc }
  | { kind: 'notPaired' | 'notSetUp' | 'noFreeDay' | 'noCandidates' | 'skipLimit' };

export interface Skip {
  reason: 'far' | 'notInMood' | 'beenThere' | null;
}

/** 収集元が、この日数のうちに巡回できていなければ、そこのイベントは使わない (サイトが変わって取れていないかもしれない)。 */
const SOURCE_FRESH_DAYS = 7;

/**
 * 案に使ってよいイベントか (公開済みは呼ぶ側で絞る)。中止になっておらず、収集元から消えていない (直近の巡回で見つかった) もの。
 * 運営が直接登録したもの (収集元がない) はいつも使う。odekake の proposable_events と同じ決まり。
 * [lastSuccess] は収集元の ID → 最後に巡回できた時刻 (ISO 8601)。
 */
export function usableEvent(e: Record<string, unknown>, lastSuccess: Map<string, unknown>, now: Date): boolean {
  if (e['cancelledAt'] != null) return false;
  const sourceId = e['sourceId'];
  if (typeof sourceId !== 'string') return true;
  const success = lastSuccess.get(sourceId);
  if (typeof success !== 'string') return false;
  if (now.getTime() - Date.parse(success) > SOURCE_FRESH_DAYS * 86_400_000) return false;
  return typeof e['lastSeenAt'] === 'string' && e['lastSeenAt'] >= success;
}

/** 地域ごとの、どのペアにも同じ材料 (その週末に開くイベント・スポット・収集元)。 */
export interface RegionMaterials {
  events: QueryDocumentSnapshot[];
  spots: QueryDocumentSnapshot[];
  lastSuccess: Map<string, unknown>;
}

/** 地域と週末の土曜から材料を返す。木曜の定期実行は、同じ地域のペアで 1 回だけ読む ([sharedMaterials])。 */
export type MaterialsLoader = (regionId: string, saturday: string) => Promise<RegionMaterials>;

/** 地域の材料を読む。イベントは、その週末より前に終わったものを読まない (終わったイベントは消さずに残るため)。 */
export async function loadMaterials(db: Firestore, regionId: string, saturday: string): Promise<RegionMaterials> {
  const [eventsSnap, spotsSnap, sourcesSnap] = await Promise.all([
    db.collection('events').where('regionId', '==', regionId).where('status', '==', 'published').where('endsOn', '>=', saturday).get(),
    db.collection('spots').where('regionId', '==', regionId).get(),
    db.collection('eventSources').where('regionId', '==', regionId).select('lastSuccessAt').get(),
  ]);
  return {
    events: eventsSnap.docs,
    spots: spotsSnap.docs,
    lastSuccess: new Map(sourcesSnap.docs.map((d) => [d.id, d.get('lastSuccessAt') as unknown])),
  };
}

/** 1 回の実行のあいだ、地域と週末ごとに材料を覚えておく読み方。 */
export function sharedMaterials(db: Firestore): MaterialsLoader {
  const cache = new Map<string, Promise<RegionMaterials>>();
  return (regionId, saturday) => {
    const key = `${regionId}/${saturday}`;
    let p = cache.get(key);
    if (!p) {
      p = loadMaterials(db, regionId, saturday);
      // 失敗したものは覚えない (次のペアで読み直す)
      p.catch(() => cache.delete(key));
      cache.set(key, p);
    }
    return p;
  };
}

/**
 * [skip] がなければ、その週の案がもうあればそれを返す (二重に呼ばれても増やさない)。
 * [skip] があれば、次の案を作れたときだけ今の案を置き換える。作れなければ今の案を残して noCandidates。
 */
export async function generateSuggestion(
  db: Firestore,
  input: { pairId: string; today: string; writer?: CopyWriter | null; skip?: Skip; now?: Date; materials?: MaterialsLoader },
): Promise<GenerateResult> {
  const { pairId, today, skip } = input;
  const pairRef = db.doc(`pairs/${pairId}`);
  const pair = (await pairRef.get()).data();
  const members: string[] = Array.isArray(pair?.members) ? pair.members : [];
  if (!pair || members.length < 2 || pair.unpairedAt != null) return { kind: 'notPaired' };
  const weekend = pair.weekend as { active?: boolean; stationId?: string; genres?: Record<string, unknown> } | undefined;
  if (!weekend?.stationId || weekend.active === false) return { kind: 'notSetUp' };

  const saturday = weekendSaturday(today);
  const ref = pairRef.collection('suggestions').doc(saturday);
  const current = (await ref.get()).data() as SuggestionDoc | undefined;
  if (current && (!skip || current.status === 'accepted')) return { kind: 'existing', id: saturday, doc: current };
  if (current && current.skipCount >= MAX_SKIPS_PER_WEEK) return { kind: 'skipLimit' };

  const sunday = addDays(saturday, 1);
  const since = addDays(saturday, -RECENT_DAYS);
  const [busySnap, plansSnap, recentSuggestions, stationSnap, placesSnap] = await Promise.all([
    pairRef.collection('busy').get(),
    pairRef.collection('plans').where('date', '>=', since).get(),
    // 案の文書の ID はその週末の土曜。最近のものだけを読む
    pairRef.collection('suggestions').where('status', '==', 'accepted').where(FieldPath.documentId(), '>=', since).get(),
    db.doc(`stations/${weekend.stationId}`).get(),
    pairRef.collection('places').get(),
  ]);

  const busy = busySnap.docs.filter((d) => members.includes(d.id)).map((d) => strings(d.get('days')));
  const planDates = plansSnap.docs.map((d) => String(d.get('date') ?? ''));
  const freeDays = freeWeekendDays(today, busy, planDates.filter((d) => d >= saturday && d <= sunday));
  if (freeDays.length === 0) return { kind: 'noFreeDay' };

  const station = stationSnap.data();
  if (!station || typeof station.regionId !== 'string') return { kind: 'notSetUp' };
  const home = { lat: Number(station.lat), lng: Number(station.lng) };

  // 出さないもの: この週にもう出した場所、最近予定にした行きたい場所、最近決めた案の場所
  const excluded = new Set<string>(current?.shownIds ?? []);
  for (const d of plansSnap.docs) {
    // 予定は、行く場所を placeIds に複数持つ
    const placeIds: unknown = d.get('placeIds');
    if (Array.isArray(placeIds)) for (const id of placeIds) if (typeof id === 'string') excluded.add(`place:${id}`);
  }
  for (const d of recentSuggestions.docs) {
    if (d.id === saturday) continue;
    for (const id of (d.get('shownIds') as string[] | undefined) ?? []) excluded.add(id);
  }

  const load = input.materials ?? ((regionId: string, sat: string) => loadMaterials(db, regionId, sat));
  const [{ events: eventDocs, spots: spotDocs, lastSuccess }, weatherSnaps] = await Promise.all([
    load(station.regionId, saturday),
    db.getAll(...freeDays.map((day) => db.doc(`weather/${station.regionId}_${day}`))),
  ]);
  const fresh = (d: QueryDocumentSnapshot) => usableEvent(d.data(), lastSuccess, input.now ?? new Date());

  const near = <T extends { lat: number; lng: number }>(x: T) => ({ ...x, distanceM: distanceMeters(home, x) });
  const events: EventCandidate[] = eventDocs
    .filter(fresh)
    .map((d) => near({
      id: d.id,
      title: String(d.get('title')),
      genre: genre(d.get('genre')) ?? 'art',
      spotId: d.get('spotId') ?? null,
      venueName: String(d.get('venueName') ?? ''),
      startsOn: String(d.get('startsOn')),
      endsOn: String(d.get('endsOn')),
      closedDates: strings(d.get('closedDates')),
      priceYen: typeof d.get('priceYen') === 'number' ? d.get('priceYen') : null,
      requiresReservation: typeof d.get('requiresReservation') === 'boolean' ? d.get('requiresReservation') : null,
      lat: Number(d.get('lat')),
      lng: Number(d.get('lng')),
      area: d.get('area') ?? null,
      distanceM: 0,
    }))
    .filter((e) => e.endsOn >= saturday && e.startsOn <= sunday && e.distanceM <= MAX_DISTANCE_M && !excluded.has(`event:${e.id}`));
  const spots: SpotCandidate[] = spotDocs
    .flatMap((d) => {
      const g = genre(d.get('genre'));
      return g ? [near({ id: d.id, name: String(d.get('name')), genre: g, isTrending: d.get('isTrending') === true, lat: Number(d.get('lat')), lng: Number(d.get('lng')), area: d.get('area') ?? null, distanceM: 0 })] : [];
    })
    .filter((s) => s.distanceM <= MAX_DISTANCE_M && !excluded.has(`spot:${s.id}`));
  const places: PlaceCandidate[] = placesSnap.docs
    .flatMap((d) => {
      const g = placeGenre(d.get('tag'));
      const lat = d.get('lat'), lng = d.get('lng');
      if (!g || typeof lat !== 'number' || typeof lng !== 'number') return [];
      return [near({ id: d.id, name: String(d.get('name')), genre: g, createdAt: savedAt(d.get('createdAt'), today), lat, lng, distanceM: 0 })];
    })
    .filter((p) => p.distanceM <= MAX_DISTANCE_M && !excluded.has(`place:${p.id}`));

  const weather: Record<string, Weather> = {};
  weatherSnaps.forEach((snap, i) => {
    const w = snap.data();
    if (w && typeof w.summary === 'string') {
      weather[freeDays[i]] = { summary: w.summary, precipitationProbability: typeof w.precipitationProbability === 'number' ? w.precipitationProbability : null };
    }
  });

  const genres = members.map((m) => strings(weekend.genres?.[m]).flatMap((g) => genre(g) ?? []));
  const draft = composeSuggestion({ genres, homeStation: String(station.name), freeDays, events, spots, places }, today, weather);
  if (!draft) return { kind: 'noCandidates' };

  const copy = await writeCopy(draft, input.writer ?? null);
  const shown = draft.stops.flatMap((s) => [s.eventId && `event:${s.eventId}`, s.placeId && `place:${s.placeId}`, s.spotId && `spot:${s.spotId}`].filter((x): x is string => !!x));
  const doc: SuggestionDoc = {
    date: draft.date,
    title: copy.title,
    reasons: copy.reasons,
    budgetText: draft.budgetText,
    weatherSummary: draft.weatherSummary,
    stops: draft.stops.map(({ genre: _genre, ...stop }) => stop),
    status: 'proposed',
    skipCount: (current?.skipCount ?? 0) + (skip ? 1 : 0),
    shownIds: [...new Set([...(current?.shownIds ?? []), ...shown])],
  };
  // 読んでから書くまでに、ほかの呼び出し (木曜の定期実行と設定の保存が重なった・ふたりが同時に別の案を押した・決めた) が
  // 案を変えていたら、書かずにそちらを返す (別の案を 2 回分進めたり、決めた案を上書きしたりしない)
  const changed = await db.runTransaction(async (tx) => {
    const now = (await tx.get(ref)).data() as SuggestionDoc | undefined;
    if (now && !sameVersion(now, current)) return now;
    tx.set(ref, { ...doc, updatedAt: FieldValue.serverTimestamp(), ...(skip ? { lastSkipReason: skip.reason } : {}) });
    return null;
  });
  if (changed) return { kind: 'existing', id: saturday, doc: changed };
  return { kind: 'created', id: saturday, doc };
}

/** 読んだときと同じ案か (作った・別の案にした・決めたで変わる項目を比べる)。 */
function sameVersion(a: SuggestionDoc | undefined, b: SuggestionDoc | undefined): boolean {
  if (!a || !b) return !a && !b;
  return a.skipCount === b.skipCount && a.status === b.status && a.title === b.title && a.date === b.date;
}

function strings(v: unknown): string[] {
  return Array.isArray(v) ? v.filter((x): x is string => typeof x === 'string') : [];
}

function genre(v: unknown): Genre | null {
  return typeof v === 'string' && (GENRES as readonly string[]).includes(v) ? (v as Genre) : null;
}

/** 行きたい場所のタグから。旅行 (trip) は半日の案にならないので使わない。ご飯以外 (お店・観光・自然・その他) は「おでかけ」。 */
export function placeGenre(tag: unknown): StopGenre | null {
  if (tag === 'food') return 'food';
  if (tag === 'trip') return null;
  return typeof tag === 'string' ? 'outing' : null;
}

/** 行きたい場所を保存した時刻 (サーバーの時刻 Timestamp) を ISO 8601 の文字列にする。読めなければ today。 */
function savedAt(value: unknown, today: string): string {
  return value instanceof Timestamp ? value.toDate().toISOString() : today;
}
