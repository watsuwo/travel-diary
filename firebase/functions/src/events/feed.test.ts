// 都道府県のイベントの一覧の作り方 (feed.ts)。
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { buildFeed, feedEvent, MAX_FEED_EVENTS, openThisWeekend, weekendSaturday, type FeedEvent } from './feed.js';

// 2026-12-10 (木)。その週末は 12月12日(土)・13日(日)。2 週間は 12月23日まで
const TODAY = '2026-12-10';

const base = { title: '紙と光', genre: 'art', venueName: '汐見区立美術館', area: '江東区', startsOn: '2026-11-01', endsOn: '2026-12-21', closedDates: [] };
const item = (id: string, o: object = {}) => feedEvent(id, { ...base, ...o })!;

test('運営向けの項目は写さず、出してよい項目だけにする。名前・会期がなければ入れない', () => {
  const e = feedEvent('e1', { ...base, extracted: { title: { evidence: '原文' } }, sourceId: 's1', sourceUrl: 'https://museum.example/a', status: 'published', priceText: '一般 1,200円' })!;
  assert.deepEqual(Object.keys(e).sort(), ['area', 'closedDates', 'endsOn', 'genre', 'hoursText', 'id', 'lat', 'lng', 'priceText', 'requiresReservation', 'startsOn', 'title', 'url', 'venueName']);
  assert.equal(e.url, 'https://museum.example/a');
  assert.equal(e.priceText, '一般 1,200円');
  assert.equal(feedEvent('e2', { ...base, title: '' }), null);
  assert.equal(feedEvent('e3', { ...base, endsOn: '12月21日' }), null);
  assert.equal(feedEvent('e4', { ...base, sourceUrl: 'javascript:alert(1)' })!.url, null, 'http・https 以外のページは開かせない');
  assert.equal(feedEvent('e5', { ...base, genre: 'other' })!.genre, null);
});

test('今日から 2 週間のうちに開いていて、終わっていないものを、終わりが近い順に入れる', () => {
  const feed = buildFeed(
    [item('later', { endsOn: '2027-01-31' }), item('ended', { endsOn: '2026-12-09' }), item('soon', { endsOn: '2026-12-13' }), item('future', { startsOn: '2026-12-24', endsOn: '2027-01-10' }), item('last', { startsOn: '2026-12-23', endsOn: '2026-12-23' })],
    [],
    TODAY,
  );
  assert.deepEqual(feed.map((e) => e.id), ['soon', 'last', 'later']);
});

test('前からあったものは入った日を引き継ぎ、新しく入ったものは今日。はじめて作ったときは新着にしない', () => {
  const first = buildFeed([item('a')], null, '2026-12-09');
  assert.equal(first[0]!.addedOn, null);
  const prev: FeedEvent[] = [{ ...item('a'), addedOn: '2026-12-05' }];
  const feed = buildFeed([item('a'), item('b')], prev, TODAY);
  assert.deepEqual(feed.map((e) => [e.id, e.addedOn]), [['a', '2026-12-05'], ['b', TODAY]]);
});

test('数の上限を超えたら、終わりが近いものから入れる', () => {
  const many = Array.from({ length: MAX_FEED_EVENTS + 5 }, (_, i) => item(`e${String(i).padStart(3, '0')}`));
  assert.equal(buildFeed(many, [], TODAY).length, MAX_FEED_EVENTS);
});

test('今週末に開いているものは、土日のどちらかが会期の中で休みの日でないもの。日曜は前日の土曜の週', () => {
  assert.equal(weekendSaturday(TODAY), '2026-12-12');
  assert.equal(weekendSaturday('2026-12-13'), '2026-12-12');
  const events = [
    item('both'),
    item('closed', { closedDates: ['2026-12-12', '2026-12-13'] }),
    item('sunOnly', { startsOn: '2026-12-13', endsOn: '2026-12-13' }),
    item('next', { startsOn: '2026-12-19' }),
  ];
  assert.deepEqual(openThisWeekend(events, TODAY).map((e) => e.id), ['both', 'sunOnly']);
  // 日曜に見ると、終わった土曜は数えない
  assert.deepEqual(openThisWeekend([item('satOnly', { startsOn: '2026-12-12', endsOn: '2026-12-12' })], '2026-12-13'), []);
});
