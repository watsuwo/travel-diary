import { test } from 'node:test';
import assert from 'node:assert/strict';
import {
  composeSuggestion,
  freeWeekendDays,
  walkMinutes,
  weekendSaturday,
  type EventCandidate,
  type PlaceCandidate,
  type SpotCandidate,
  type SuggestionContext,
} from './compose.js';
import { fallbackCopy, isValidCopy } from './copy.js';

// 2026-12-03 (木)。その週末は 12月5日(土)・6日(日)。
const TODAY = '2026-12-03';
const SAT = '2026-12-05';
const SUN = '2026-12-06';
const MUSEUM = { lat: 35.68, lng: 139.8 };

function event(o: Partial<EventCandidate> = {}): EventCandidate {
  return {
    id: 'e1',
    title: '紙と光',
    genre: 'art',
    spotId: 's-museum',
    venueName: '汐見区立美術館',
    startsOn: '2026-10-01',
    endsOn: '2026-12-20',
    closedDates: [],
    priceYen: 1200,
    requiresReservation: null,
    ...MUSEUM,
    distanceM: 800,
    area: '清澄白河',
    ...o,
  };
}

function spot(o: Partial<SpotCandidate> & { id: string }): SpotCandidate {
  return { name: o.id, genre: 'cafe', isTrending: false, lat: MUSEUM.lat + 0.003, lng: MUSEUM.lng, distanceM: 900, area: '清澄白河', ...o };
}

function place(o: Partial<PlaceCandidate> & { id: string }): PlaceCandidate {
  return { name: o.id, genre: 'food', both: false, createdAt: '2026-11-01T00:00:00.000Z', lat: MUSEUM.lat, lng: MUSEUM.lng - 0.003, distanceM: 1000, ...o };
}

function context(o: Partial<SuggestionContext> = {}): SuggestionContext {
  return {
    genres: [['art', 'cafe'], ['art', 'cafe']],
    homeStation: '清澄白河',
    freeDays: [SAT, SUN],
    events: [event()],
    spots: [
      spot({ id: 's-museum', name: '汐見区立美術館', genre: 'art', ...MUSEUM }),
      spot({ id: 's-cafe', name: '珈琲 汐見' }),
      spot({ id: 's-bakery', name: 'ベーカリー 小名木', genre: 'food', lat: MUSEUM.lat - 0.003 }),
    ],
    places: [],
    ...o,
  };
}

test('その週末の土曜。日曜は前日、それ以外はその週の土曜', () => {
  assert.equal(weekendSaturday('2026-12-03'), SAT);
  assert.equal(weekendSaturday(SAT), SAT);
  assert.equal(weekendSaturday(SUN), SAT);
  assert.equal(weekendSaturday('2026-12-07'), '2026-12-12');
});

test('空いている日は、ふたりとも予定ありでない週末の日。ふたりの予定があれば空', () => {
  assert.deepEqual(freeWeekendDays(TODAY, [[], []], []), [SAT, SUN]);
  assert.deepEqual(freeWeekendDays(TODAY, [[SAT], []], []), [SUN]);
  assert.deepEqual(freeWeekendDays(TODAY, [[SAT], [SUN]], []), []);
  assert.deepEqual(freeWeekendDays(TODAY, [[], []], [SUN]), []);
  // 日曜に作るなら日曜だけ
  assert.deepEqual(freeWeekendDays(SUN, [[], []], []), [SUN]);
});

test('イベントを主役に、休憩の店を前に置いて 13 時から組む', () => {
  const draft = composeSuggestion(context(), TODAY)!;
  assert.equal(draft.pattern, 'event');
  assert.equal(draft.date, SAT);
  assert.deepEqual(draft.stops.map((s) => s.name), ['珈琲 汐見', '紙と光', 'ベーカリー 小名木']);
  assert.equal(draft.stops[0].startsAt, '13:00');
  assert.equal(draft.stops[1].isMain, true);
  assert.equal(draft.budgetText, '入場料 1人1,200円');
  // 主役の会場 (s-museum) は添えない
  assert.ok(!draft.stops.some((s) => s.spotId === 's-museum' && !s.isMain));
});

test('土曜が予定ありなら日曜にする。休館日の日は使わない', () => {
  assert.equal(composeSuggestion(context({ freeDays: [SUN] }), TODAY)!.date, SUN);
  const closed = composeSuggestion(context({ freeDays: [SAT], events: [event({ closedDates: [SAT] })] }), TODAY);
  assert.equal(closed, null);
});

test('ふたりとも行きたい場所は、イベントより高く主役になる', () => {
  const draft = composeSuggestion(
    context({ places: [place({ id: 'p-ramen', name: 'らーめん一番', both: true, lat: MUSEUM.lat + 0.004 })] }),
    TODAY,
  )!;
  assert.equal(draft.pattern, 'place');
  assert.equal(draft.stops.find((s) => s.isMain)!.placeId, 'p-ramen');
  assert.equal(draft.stops.find((s) => s.isMain)!.note, 'ふたりとも行きたい場所');
});

test('ひとりだけの行きたい場所は、会期が今週末で終わるイベントに負ける', () => {
  const draft = composeSuggestion(
    context({ events: [event({ endsOn: SUN })], places: [place({ id: 'p-ramen', lat: MUSEUM.lat + 0.004 })] }),
    TODAY,
  )!;
  assert.equal(draft.pattern, 'event');
  assert.ok(draft.facts.includes('「紙と光」は今週末で終わる'));
  // 行きたい場所は、徒歩圏なら添える
  assert.ok(draft.stops.some((s) => s.placeId === 'p-ramen' && s.note === '行きたい場所'));
});

test('添えられる店がない主役は使わない。空いている日がなければ作らない', () => {
  assert.equal(composeSuggestion(context({ spots: [] }), TODAY), null);
  assert.equal(composeSuggestion(context({ freeDays: [] }), TODAY), null);
});

test('雨なら屋内の主役を高くし、事実に予報を入れる', () => {
  const park = event({ id: 'e-park', title: '冬の公園まつり', genre: 'nature', spotId: null });
  const draft = composeSuggestion(context({ genres: [[], []], events: [park, event()] }), TODAY, {
    [SAT]: { summary: '雨', precipitationProbability: 80 },
  })!;
  assert.equal(draft.stops.find((s) => s.isMain)!.eventId, 'e1');
  assert.ok(draft.facts.some((f) => f.startsWith('当日の予報は雨')));
});

test('AI に渡す事実に、ふたりの呼び名や記念日は入らない (場所のことだけ)', () => {
  const draft = composeSuggestion(context({ places: [place({ id: 'p1', name: '海辺のカフェ', genre: 'outing', both: true, lat: MUSEUM.lat + 0.004 })] }), TODAY)!;
  for (const f of draft.facts) assert.ok(!/さき|けんた|付き合/.test(f), f);
});

test('決まった形の文章は、長さの決まりに合う', () => {
  const draft = composeSuggestion(context({ events: [event({ endsOn: SUN })] }), TODAY, { [SAT]: { summary: '晴れ', precipitationProbability: 10 } })!;
  const copy = fallbackCopy(draft);
  assert.ok(isValidCopy(copy), JSON.stringify(copy));
  assert.equal(copy.title, '清澄白河でアートとコーヒーの土曜の午後');
  assert.deepEqual(copy.reasons, ['晴れて散歩日和', '会期が今週末まで']);
});

test('徒歩の分数は、直線を 1.3 倍して分速 80m', () => {
  assert.equal(walkMinutes(MUSEUM, MUSEUM), 1);
  assert.equal(walkMinutes(MUSEUM, { lat: MUSEUM.lat + 0.003, lng: MUSEUM.lng }), 6);
});
