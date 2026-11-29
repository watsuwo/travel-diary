// 週末の案の組み立て。外部につながない処理だけを置き、テストできるようにする。
// 何を・なぜは docs/PRODUCT.md の「週末の案」、画面は docs/DESIGN.md の「週末の案」。
// odekake (別のリポジトリ) の supabase/functions/_shared/plan/compose.ts をペア向けに直したもの:
//   - 好きな過ごし方は 2 人分。ふたりとも選んだものを高くする
//   - 「いつか行きたい」の代わりに、ペアの行きたい場所 (位置のあるもの) を材料にする。ふたりとも行きたい場所を一番高く
//   - 出かける日は、ふたりとも空いている週末の日 (freeDays) の中から選ぶ
// 段階 0 の確認用。まだ index.ts から export しない (デプロイしない)。

/** 好きな過ごし方。画面の名前は docs/glossary.md の「好きな過ごし方」。 */
export const GENRES = ['cafe', 'food', 'art', 'nature', 'shopping', 'workshop', 'music'] as const;
export type Genre = (typeof GENRES)[number];
/** 行きたい場所のうち、タグからは過ごし方が分からないもの (タグ「おでかけ」)。好きな過ごし方には出さない。 */
export type StopGenre = Genre | 'outing';

export const GENRE_LABELS: Record<StopGenre, string> = {
  cafe: 'カフェ',
  food: 'ご飯',
  art: '展示',
  nature: '自然・公園',
  shopping: '買い物',
  workshop: '体験',
  music: '音楽・ライブ',
  outing: 'おでかけ',
};

export interface LatLng {
  lat: number;
  lng: number;
}

/** 運営が確かめて出してよいイベント。 */
export interface EventCandidate extends LatLng {
  id: string;
  title: string;
  genre: Genre;
  spotId: string | null;
  venueName: string;
  startsOn: string;
  endsOn: string;
  /** 会期の中で休みの日 (yyyy-MM-dd)。 */
  closedDates: string[];
  priceYen: number | null;
  requiresReservation: boolean | null;
  distanceM: number;
  area: string | null;
}

/** 運営が登録した店・スポット。 */
export interface SpotCandidate extends LatLng {
  id: string;
  name: string;
  genre: Genre;
  isTrending: boolean;
  distanceM: number;
  area: string | null;
}

/** ペアの行きたい場所 (位置のあるもの)。 */
export interface PlaceCandidate extends LatLng {
  id: string;
  name: string;
  genre: StopGenre;
  /** ふたりともハートを付けた */
  both: boolean;
  createdAt: string;
  distanceM: number;
}

export interface SuggestionContext {
  /** ふたりそれぞれの好きな過ごし方 (選んでいない人は空)。 */
  genres: Genre[][];
  homeStation: string;
  /** ふたりとも空いている日 (早い順)。 */
  freeDays: string[];
  events: EventCandidate[];
  spots: SpotCandidate[];
  places: PlaceCandidate[];
}

export interface DraftStop extends LatLng {
  position: number;
  startsAt: string;
  name: string;
  note: string | null;
  walkMinutes: number | null;
  isMain: boolean;
  genre: StopGenre;
  placeId: string | null;
  spotId: string | null;
  eventId: string | null;
}

export interface DraftSuggestion {
  date: string;
  pattern: 'event' | 'place' | 'spot';
  area: string;
  stops: DraftStop[];
  budgetText: string | null;
  /** 文章を書くときの材料。場所についての事実だけを入れ、ふたりのことは入れない。 */
  facts: string[];
  weatherSummary: string | null;
}

export interface Weather {
  summary: string;
  precipitationProbability: number | null;
}

/** 徒歩で添えてよい分数。 */
export const MAX_WALK_MINUTES = 15;
/** 出かける駅から、材料にしてよい直線距離。 */
export const MAX_DISTANCE_M = 15_000;
const START_TIME = 13 * 60;

/** 滞在の目安 (分)。 */
const STAY_MINUTES: Record<StopGenre, number> = {
  cafe: 60,
  food: 60,
  art: 90,
  nature: 90,
  shopping: 60,
  workshop: 120,
  music: 120,
  outing: 90,
};

const INDOOR: StopGenre[] = ['art', 'workshop', 'shopping', 'cafe', 'food'];

interface Main extends LatLng {
  id: string;
  spotId: string | null;
  placeId: string | null;
  name: string;
  genre: StopGenre;
  day: string;
  area: string;
  pattern: DraftSuggestion['pattern'];
  score: number;
  event?: EventCandidate;
  place?: PlaceCandidate;
  spot?: SpotCandidate;
}

/** 添える候補 (運営のスポットか、ペアの行きたい場所)。 */
interface Companion extends LatLng {
  id: string;
  name: string;
  genre: StopGenre;
  spotId: string | null;
  placeId: string | null;
  isTrending: boolean;
  place?: PlaceCandidate;
}

export function isRainy(weather?: Weather): boolean {
  return !!weather && ((weather.precipitationProbability ?? 0) >= 60 || weather.summary === '雨' || weather.summary === '雪');
}

/**
 * 主役を 1 つ選び、徒歩圏の店を 1〜2 つ添えて、半日のタイムラインを組む。
 * 添えられるものがない主役は使わない。空いている日がない・組めないときは null。
 * [today] より前の日は使わない。
 */
export function composeSuggestion(
  context: SuggestionContext,
  today: string,
  weather: Record<string, Weather> = {},
): DraftSuggestion | null {
  const days = context.freeDays.filter((day) => day >= today).sort();
  if (days.length === 0) return null;
  const liked = likedCounts(context.genres);
  const mains = mainCandidates(context, days, today, liked)
    .map((main) => ({ ...main, score: main.score + weatherWeight(main.genre, weather[main.day]) }))
    .sort((a, b) => b.score - a.score || a.id.localeCompare(b.id));
  for (const main of mains) {
    const companions = pickCompanions(context, main, liked, weather[main.day]);
    if (companions.length === 0) continue;
    const draft = build(main, companions, days[0]);
    const w = weather[main.day];
    draft.weatherSummary = w?.summary ?? null;
    if (w) {
      draft.facts.push(`当日の予報は${w.summary}${w.precipitationProbability === null ? '' : `、降水確率${w.precipitationProbability}%`}`);
    }
    return draft;
  }
  return null;
}

/** 過ごし方ごとに、何人が好きと選んだか。 */
function likedCounts(genres: Genre[][]): Map<StopGenre, number> {
  const counts = new Map<StopGenre, number>();
  for (const mine of genres) {
    for (const g of new Set(mine)) counts.set(g, (counts.get(g) ?? 0) + 1);
  }
  return counts;
}

/** ふたりとも好きなら +4、ひとりなら +2.5。 */
function likedWeight(liked: Map<StopGenre, number>, genre: StopGenre): number {
  const n = liked.get(genre) ?? 0;
  return n >= 2 ? 4 : n === 1 ? 2.5 : 0;
}

function mainCandidates(context: SuggestionContext, days: string[], today: string, liked: Map<StopGenre, number>): Main[] {
  const first = days[0];
  const sunday = addDays(weekendSaturday(first), 1);
  const mains: Main[] = [];

  for (const event of context.events) {
    // 空いている日のうち、開いている最初の日に行く
    const day = days.find((d) => event.startsOn <= d && d <= event.endsOn && !event.closedDates.includes(d));
    if (!day) continue;
    let score = 1 + likedWeight(liked, event.genre) - event.distanceM / 4000;
    if (event.endsOn <= sunday) score += 3;
    else if (daysBetween(day, event.endsOn) <= 7) score += 1.5;
    mains.push({
      id: `event:${event.id}`,
      spotId: event.spotId,
      placeId: null,
      name: event.title,
      genre: event.genre,
      day,
      lat: event.lat,
      lng: event.lng,
      area: event.area ?? event.venueName,
      pattern: 'event',
      score,
      event,
    });
  }

  for (const place of context.places) {
    let score = 2 + (place.both ? 2 : 0) + likedWeight(liked, place.genre) - place.distanceM / 4000;
    score += Math.min(Math.max(daysBetween(place.createdAt.slice(0, 10), today), 0) / 28, 2);
    mains.push({
      id: `place:${place.id}`,
      spotId: null,
      placeId: place.id,
      name: place.name,
      genre: place.genre,
      day: first,
      lat: place.lat,
      lng: place.lng,
      area: context.homeStation,
      pattern: 'place',
      score,
      place,
    });
  }

  for (const spot of context.spots) {
    // 主役にできる運営のスポットは、話題の店として登録したものだけ
    if (!spot.isTrending) continue;
    const score = 1.5 + likedWeight(liked, spot.genre) - spot.distanceM / 4000;
    mains.push({
      id: `spot:${spot.id}`,
      spotId: spot.id,
      placeId: null,
      name: spot.name,
      genre: spot.genre,
      day: first,
      lat: spot.lat,
      lng: spot.lng,
      area: spot.area ?? context.homeStation,
      pattern: 'spot',
      score,
      spot,
    });
  }
  return mains;
}

/** 主役から徒歩圏の店を、休憩に寄れる店を優先して 2 つまで選ぶ。過ごし方は重ねない。 */
function pickCompanions(context: SuggestionContext, main: Main, liked: Map<StopGenre, number>, weather?: Weather): Companion[] {
  const pool: Companion[] = [
    ...context.spots.map((s) => ({ id: `spot:${s.id}`, name: s.name, genre: s.genre, lat: s.lat, lng: s.lng, spotId: s.id, placeId: null, isTrending: s.isTrending })),
    ...context.places.map((p) => ({ id: `place:${p.id}`, name: p.name, genre: p.genre, lat: p.lat, lng: p.lng, spotId: null, placeId: p.id, isTrending: false, place: p })),
  ];
  const scored = pool
    .filter((c) => c.id !== main.id && !(main.spotId && c.spotId === main.spotId))
    .map((c) => ({ c, walk: walkMinutes(main, c) }))
    .filter(({ walk }) => walk <= MAX_WALK_MINUTES)
    .map(({ c, walk }) => {
      let score = -walk / 10;
      if (c.genre === 'cafe' || c.genre === 'food') score += 2;
      score += likedWeight(liked, c.genre) / 2.5;
      if (c.isTrending) score += 1;
      if (c.place) score += c.place.both ? 2.5 : 1.5;
      score += weatherWeight(c.genre, weather) / 2;
      return { c, score };
    })
    .sort((a, b) => b.score - a.score || a.c.id.localeCompare(b.c.id));

  const picked: Companion[] = [];
  const genres = new Set<StopGenre>([main.genre]);
  for (const { c } of scored) {
    // 「おでかけ」のタグの場所は何をする所か分からないので、重なりを気にしない
    if (c.genre !== 'outing' && genres.has(c.genre)) continue;
    picked.push(c);
    genres.add(c.genre);
    if (picked.length === 2) break;
  }
  return picked;
}

function build(main: Main, companions: Companion[], firstDay: string): DraftSuggestion {
  type Stop = Omit<DraftStop, 'position' | 'startsAt' | 'walkMinutes'>;
  const mainStop: Stop = {
    name: main.name,
    genre: main.genre,
    lat: main.lat,
    lng: main.lng,
    placeId: main.placeId,
    spotId: main.spotId,
    eventId: main.event?.id ?? null,
    note: mainNote(main),
    isMain: true,
  };
  const companionStop = (c: Companion): Stop => ({
    name: c.name,
    genre: c.genre,
    lat: c.lat,
    lng: c.lng,
    placeId: c.placeId,
    spotId: c.spotId,
    eventId: null,
    note: c.place ? (c.place.both ? 'ふたりとも行きたい場所' : '行きたい場所') : null,
    isMain: false,
  });
  // 2 つ添えるときは、休憩の店を主役の前に置く (カフェ → 企画展 → ベーカリー)
  const [a, b] = companions;
  const ordered = b ? [companionStop(a), mainStop, companionStop(b)] : [mainStop, companionStop(a)];

  const stops: DraftStop[] = [];
  let time = START_TIME;
  ordered.forEach((stop, i) => {
    const prev = i > 0 ? ordered[i - 1] : null;
    const walk = prev ? walkMinutes(prev, stop) : null;
    if (prev) time = roundUpToHalfHour(time + STAY_MINUTES[prev.genre] + walk!);
    stops.push({ ...stop, position: i + 1, startsAt: formatTime(time), walkMinutes: walk });
  });

  return {
    date: main.day,
    pattern: main.pattern,
    area: main.area,
    stops,
    budgetText: budgetText(main),
    facts: facts(main, companions, firstDay),
    weatherSummary: null,
  };
}

function weatherWeight(genre: StopGenre, weather?: Weather): number {
  if (!weather) return 0;
  if (isRainy(weather)) return INDOOR.includes(genre) ? 1.25 : genre === 'nature' ? -1.25 : 0;
  return weather.summary === '晴れ' && genre === 'nature' ? 0.75 : 0;
}

function mainNote(main: Main): string | null {
  if (main.place) return main.place.both ? 'ふたりとも行きたい場所' : '行きたい場所';
  const event = main.event;
  if (!event) return null;
  const parts: string[] = [];
  if (daysBetween(main.day, event.endsOn) <= 14) parts.push(`${formatMonthDay(event.endsOn)}まで`);
  if (event.priceYen === 0) parts.push('入場無料');
  else if (event.priceYen != null) parts.push(`入場${event.priceYen.toLocaleString('ja-JP')}円`);
  if (event.requiresReservation) parts.push('予約が必要');
  return parts.length > 0 ? parts.join('・') : null;
}

/** 分かっている料金だけで書く。分からなければ書かない。 */
function budgetText(main: Main): string | null {
  const price = main.event?.priceYen;
  if (price == null) return null;
  return price === 0 ? '入場無料' : `入場料 1人${price.toLocaleString('ja-JP')}円`;
}

/** 文章を書く AI に渡す事実。ふたりの呼び名・記念日などは入れない (docs/PRODUCT.md「週末の案」のプライバシー)。 */
function facts(main: Main, companions: Companion[], firstDay: string): string[] {
  const out: string[] = [];
  const event = main.event;
  if (event) {
    const sunday = addDays(weekendSaturday(firstDay), 1);
    if (event.endsOn <= sunday) out.push(`「${event.title}」は今週末で終わる`);
    else if (daysBetween(main.day, event.endsOn) <= 7) out.push(`「${event.title}」は${formatMonthDay(event.endsOn)}まで`);
    if (event.startsOn >= addDays(main.day, -6)) out.push(`「${event.title}」は始まったばかり`);
  }
  if (main.spot?.isTrending) out.push(`${main.name}は運営が選んだ話題の店`);
  for (const p of [main.place, ...companions.map((c) => c.place)]) {
    if (p) out.push(p.both ? `${p.name}はふたりとも行きたい場所` : `${p.name}は行きたい場所に保存してある`);
  }
  return out;
}

/** 直線距離を 1.3 倍し、分速 80m で歩いた分数。経路の API をつなぐまでの目安。 */
export function walkMinutes(from: LatLng, to: LatLng): number {
  return Math.max(1, Math.ceil((distanceMeters(from, to) * 1.3) / 80));
}

export function distanceMeters(a: LatLng, b: LatLng): number {
  const rad = Math.PI / 180;
  const dLat = (b.lat - a.lat) * rad;
  const dLng = (b.lng - a.lng) * rad;
  const h = Math.sin(dLat / 2) ** 2 + Math.cos(a.lat * rad) * Math.cos(b.lat * rad) * Math.sin(dLng / 2) ** 2;
  return 2 * 6_371_000 * Math.asin(Math.sqrt(h));
}

function roundUpToHalfHour(minutes: number): number {
  return Math.ceil(minutes / 30) * 30;
}

function formatTime(minutes: number): string {
  return `${Math.floor(minutes / 60).toString().padStart(2, '0')}:${(minutes % 60).toString().padStart(2, '0')}`;
}

function formatMonthDay(date: string): string {
  const [, m, d] = date.split('-').map(Number);
  return `${m}月${d}日`;
}

export function addDays(date: string, days: number): string {
  const d = new Date(`${date}T00:00:00Z`);
  d.setUTCDate(d.getUTCDate() + days);
  return d.toISOString().slice(0, 10);
}

export function daysBetween(from: string, to: string): number {
  return Math.round((Date.parse(`${to}T00:00:00Z`) - Date.parse(`${from}T00:00:00Z`)) / 86_400_000);
}

/** その週末の土曜日 (案の ID)。日曜は前日の土曜の週に入れる。 */
export function weekendSaturday(today: string): string {
  const weekday = new Date(`${today}T00:00:00Z`).getUTCDay(); // 0 は日曜
  return weekday === 0 ? addDays(today, -1) : addDays(today, 6 - weekday);
}

/**
 * その週末で、ふたりとも空いている日。今日より前の日は入れない。
 * ふたりの予定がその週末に 1 つでもあれば、もう決まっているので空にする (docs/PRODUCT.md「週末の案」の「どの日」)。
 */
export function freeWeekendDays(today: string, busyByMember: string[][], planDates: string[]): string[] {
  const saturday = weekendSaturday(today);
  const weekend = [saturday, addDays(saturday, 1)];
  if (planDates.some((d) => weekend.includes(d))) return [];
  const busy = new Set(busyByMember.flat());
  return weekend.filter((d) => d >= today && !busy.has(d));
}
