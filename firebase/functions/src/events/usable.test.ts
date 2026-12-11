import { test } from 'node:test';
import assert from 'node:assert/strict';
import { usableEvent } from './usable.js';

test('出すイベントは、中止でなく、収集元が 15 日のうちに巡回できて (巡回は週に 1 回)、その巡回で見つかったもの', () => {
  const now = new Date('2026-12-03T11:00:00Z');
  const sources = new Map<string, unknown>([
    ['fresh', '2026-12-02T18:17:00Z'],
    ['stale', '2026-11-02T18:17:00Z'],
    ['twoWeeks', '2026-11-19T18:17:00Z'],
  ]);
  const seen = { sourceId: 'fresh', lastSeenAt: '2026-12-02T18:17:00Z', cancelledAt: null };
  assert.equal(usableEvent(seen, sources, now), true);
  assert.equal(usableEvent({ ...seen, cancelledAt: '2026-12-01T00:00:00Z' }, sources, now), false, '中止');
  assert.equal(usableEvent({ ...seen, lastSeenAt: '2026-12-01T18:17:00Z' }, sources, now), false, '直近の巡回で見つからなかった');
  assert.equal(usableEvent({ ...seen, sourceId: 'stale', lastSeenAt: '2026-11-02T18:17:00Z' }, sources, now), false, '巡回できていない');
  assert.equal(usableEvent({ ...seen, sourceId: 'twoWeeks', lastSeenAt: '2026-11-19T18:17:00Z' }, sources, now), true, '2 週前の巡回で見つかった (1 回失敗しても出す)');
  assert.equal(usableEvent({ ...seen, sourceId: 'gone' }, sources, now), false, '収集元が消えた');
  assert.equal(usableEvent({ title: '運営が登録した' }, sources, now), true, '収集元がないものはいつも使う');
});
