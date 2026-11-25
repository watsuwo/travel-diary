import { test } from 'node:test';
import assert from 'node:assert/strict';
import { deletionCutoff, pairsToDelete, storagePrefix } from './purge.js';

const now = new Date('2026-01-31T00:00:00Z');

test('消してよい境目は、いまの 30 日前', () => {
  assert.equal(deletionCutoff(now).toISOString(), '2026-01-01T00:00:00.000Z');
});

test('解除から 30 日たったペアだけを選ぶ', () => {
  const ids = pairsToDelete(
    [
      { id: 'just30', unpairedAt: new Date('2026-01-01T00:00:00.000Z') },
      { id: 'older', unpairedAt: new Date('2025-12-01T00:00:00Z') },
      { id: 'notYet', unpairedAt: new Date('2026-01-01T00:00:00.001Z') },
      { id: 'paired', unpairedAt: null },
    ],
    now,
  );
  assert.deepEqual(ids, ['just30', 'older']);
});

test('0 件なら何も選ばない', () => {
  assert.deepEqual(pairsToDelete([], now), []);
});

test('写真の置き場所はそのペアの下だけ。ID がおかしいと投げる', () => {
  assert.equal(storagePrefix('abc'), 'pairs/abc/');
  assert.throws(() => storagePrefix(''));
  assert.throws(() => storagePrefix('a/b'));
});
