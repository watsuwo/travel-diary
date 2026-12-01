import { test } from 'node:test';
import assert from 'node:assert/strict';
import { buildMessage, CATEGORY, parseSettings, routeFor, wants } from '../notify.js';
import type { SuggestionDoc } from './generate.js';
import { parseAcceptRequest, parseSettingsRequest, parseSkipRequest, planFromSuggestion, RequestError, suggestionPlanId } from './requests.js';

const SAT = '2026-12-05';

function code(f: () => unknown): string | undefined {
  try {
    f();
  } catch (e) {
    return e instanceof RequestError ? e.code : 'other';
  }
  return undefined;
}

test('設定の保存は、駅の ID と、決まった好きな過ごし方を 3 つまで (重なりは 1 つに)', () => {
  assert.deepEqual(parseSettingsRequest({ stationId: 'kiyosumi', genres: ['art', 'cafe', 'art'] }), { stationId: 'kiyosumi', genres: ['art', 'cafe'] });
  assert.deepEqual(parseSettingsRequest({ stationId: 'kiyosumi', genres: [] }), { stationId: 'kiyosumi', genres: [] });
  assert.equal(code(() => parseSettingsRequest({ stationId: 'kiyosumi', genres: ['art', 'cafe', 'food', 'music'] })), 'invalid-argument');
  assert.equal(code(() => parseSettingsRequest({ stationId: 'kiyosumi', genres: ['date'] })), 'invalid-argument');
  // 駅の ID でパスをたどらせない
  for (const stationId of ['../pairs/x', 'a/b', '', 'x'.repeat(65), 1]) {
    assert.equal(code(() => parseSettingsRequest({ stationId, genres: [] })), 'invalid-argument', String(stationId));
  }
  assert.equal(code(() => parseSettingsRequest(null)), 'invalid-argument');
  assert.equal(code(() => parseSettingsRequest(['kiyosumi'])), 'invalid-argument');
});

test('別の案・この案で行くは、今週の案だけ。理由は決まったものか、なし', () => {
  assert.deepEqual(parseSkipRequest({ weekId: SAT, reason: 'far' }, SAT), { weekId: SAT, skip: { reason: 'far' } });
  assert.deepEqual(parseSkipRequest({ weekId: SAT }, SAT), { weekId: SAT, skip: { reason: null } });
  assert.equal(code(() => parseSkipRequest({ weekId: SAT, reason: 'boring' }, SAT)), 'invalid-argument');
  assert.equal(code(() => parseSkipRequest({ weekId: '2026-11-28' }, SAT)), 'failed-precondition');
  assert.deepEqual(parseAcceptRequest({ weekId: SAT }, SAT), { weekId: SAT });
  assert.equal(code(() => parseAcceptRequest({ weekId: '../x' }, SAT)), 'invalid-argument');
  assert.equal(code(() => parseAcceptRequest({ weekId: '2026-12-12' }, SAT)), 'failed-precondition');
});

test('案から作る予定は、案のタイトル・3 か所・主役の位置を持ち、作った人は押した人', () => {
  const stop = (o: Partial<SuggestionDoc['stops'][number]>) => ({
    position: 0, startsAt: '13:00', name: 'x', note: null, walkMinutes: null, isMain: false, lat: 35.6, lng: 139.7, placeId: null, spotId: null, eventId: null, ...o,
  });
  const doc: SuggestionDoc = {
    date: '2026-12-06',
    title: '清澄白河でアートとご飯の日曜の午後',
    reasons: ['会期が今週末まで'],
    budgetText: null,
    weatherSummary: null,
    stops: [
      stop({ name: 'らーめん一番', placeId: 'p-ramen', lat: 35.684 }),
      stop({ position: 1, startsAt: '14:00', name: '紙と光', isMain: true, eventId: 'e1', walkMinutes: 6, lat: 35.68, lng: 139.8 }),
    ],
    status: 'proposed',
    skipCount: 0,
    shownIds: [],
  };
  const plan = planFromSuggestion(doc, 'b', SAT);
  assert.equal(plan.title, doc.title);
  assert.equal(plan.date, '2026-12-06');
  assert.equal(plan.createdBy, 'b');
  assert.deepEqual(plan.placeIds, [], '主役が行きたい場所でなければ、行きたい場所につながない');
  assert.ok('createdAt' in plan && 'updatedAt' in plan, '作った時刻と直した時刻も書く (サーバーの時刻)');
  assert.ok(!('placeId' in plan) && !('memo' in plan));
  assert.deepEqual([plan.lat, plan.lng], [35.68, 139.8]);
  assert.equal(plan.suggestionId, SAT);
  assert.deepEqual((plan.stops as { name: string; startsAt: string }[]).map((s) => `${s.startsAt} ${s.name}`), ['13:00 らーめん一番', '14:00 紙と光']);
  // 予定に、運営の店・イベントの ID は持たせない (アプリで使わない)
  assert.ok(!('eventId' in (plan.stops as object[])[1]));
});

test('案から作る予定の ID は、ペアと週で決まり、アプリの ID と同じ形', () => {
  const id = suggestionPlanId('pair1', SAT);
  assert.match(id, /^[a-z0-9]{20}$/);
  assert.equal(suggestionPlanId('pair1', SAT), id);
  assert.notEqual(suggestionPlanId('pair2', SAT), id);
  assert.notEqual(suggestionPlanId('pair1', '2026-12-12'), id);
});

test('週末の案の通知は、設定の「週末の案」で切れ、中身を出さない人には日付だけ', () => {
  assert.equal(CATEGORY.weekendIdea, 'weekendIdea');
  assert.equal(wants('weekendIdea', parseSettings({ categories: { weekendIdea: false } })), false);
  assert.equal(wants('weekendIdea', parseSettings({})), true);
  const vars = { partner: '', plan: '清澄白河でアートの午後', date: SAT };
  assert.deepEqual(buildMessage('weekendIdea', vars, { lang: 'ja', hideContent: false }), { title: '今週末の案が届きました', body: '12月5日(土) 清澄白河でアートの午後' });
  assert.deepEqual(buildMessage('weekendIdea', vars, { lang: 'ja', hideContent: true }), { title: '今週末の案が届きました', body: '12月5日(土)' });
  assert.equal(routeFor('weekendIdea', {}), 'weekend');
});
