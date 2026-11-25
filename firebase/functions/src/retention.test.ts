import { test } from 'node:test';
import assert from 'node:assert/strict';
import { deletableAt, isDeletable } from './retention.js';

const unpaired = new Date('2026-01-01T00:00:00Z');

test('解除から 30 日後に消してよくなる', () => {
  assert.equal(deletableAt(unpaired).toISOString(), '2026-01-31T00:00:00.000Z');
});

test('30 日の 1 ミリ秒前は消さない。ちょうど 30 日なら消す', () => {
  assert.equal(isDeletable(unpaired, new Date('2026-01-30T23:59:59.999Z')), false);
  assert.equal(isDeletable(unpaired, new Date('2026-01-31T00:00:00.000Z')), true);
});
