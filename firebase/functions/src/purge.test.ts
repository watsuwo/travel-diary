import { test } from 'node:test';
import assert from 'node:assert/strict';
import { deletionCutoff, pairsToDelete, pointsTo, relatedDocs, storagePrefix } from './purge.js';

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

test('メンバーの users と招待コードを見直す。形のおかしい値は使わない', () => {
  assert.deepEqual(relatedDocs({ members: ['alice', 'bob'], inviteCode: 'ABC234' }), {
    users: ['users/alice', 'users/bob'],
    invite: 'invites/ABC234',
  });
  assert.deepEqual(relatedDocs({ members: ['alice', '', 'a/b', 3] }), { users: ['users/alice'], invite: null });
  assert.deepEqual(relatedDocs({}), { users: [], invite: null });
});

test('まだこのペアを指している文書だけを書き換える', () => {
  assert.equal(pointsTo({ pairId: 'p1' }, 'p1'), true);
  assert.equal(pointsTo({ pairId: 'p2' }, 'p1'), false);
  assert.equal(pointsTo({}, 'p1'), false);
  assert.equal(pointsTo(undefined, 'p1'), false);
});
