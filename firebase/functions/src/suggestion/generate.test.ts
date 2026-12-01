// 行きたい場所のタグから、案のジャンルへの置き換え (generate.ts の placeGenre)。
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { placeGenre } from './generate.js';

test('行きたい場所のタグは、ご飯は food、旅行は案に使わず、ほかは outing', () => {
  assert.equal(placeGenre('food'), 'food');
  assert.equal(placeGenre('trip'), null);
  for (const tag of ['shop', 'sightseeing', 'nature', 'other']) assert.equal(placeGenre(tag), 'outing', tag);
  assert.equal(placeGenre(undefined), null);
});
