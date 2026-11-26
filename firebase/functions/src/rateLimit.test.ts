import { test } from 'node:test';
import assert from 'node:assert/strict';
import { counted, isLimited, JOIN_FAILURES_PER_USER, toWindow } from './rateLimit.js';

const limit = { max: 3, windowMs: 1000 };

test('窓のあいだに max 回数えると、上限に達する', () => {
  let w: unknown = undefined;
  for (let i = 0; i < 3; i++) {
    assert.equal(isLimited(w, 100 + i, limit), false);
    w = counted(w, 100 + i, limit);
  }
  assert.deepEqual(w, { count: 3, since: 100 });
  assert.equal(isLimited(w, 500, limit), true);
});

test('窓が過ぎると、数え直す', () => {
  const w = { count: 3, since: 100 };
  assert.equal(isLimited(w, 1100, limit), false);
  assert.deepEqual(counted(w, 1100, limit), { count: 1, since: 1100 });
});

test('形の違う記録や、未来の時刻の記録は、数えていないことにする', () => {
  assert.equal(toWindow({ count: '3', since: 1 }), null);
  assert.equal(isLimited({ count: 99, since: 'x' }, 0, limit), false);
  // 時計がずれて未来から始まった窓は使わない (いつまでも断り続けないように)
  assert.equal(isLimited({ count: 99, since: 10_000 }, 0, limit), false);
});

test('参加の失敗は、1 人あたり 1 時間に 10 回まで (32 文字の 6 桁 ≒ 10 億通りを総当たりできない)', () => {
  assert.equal(JOIN_FAILURES_PER_USER.max, 10);
  assert.equal(JOIN_FAILURES_PER_USER.windowMs, 60 * 60 * 1000);
});
