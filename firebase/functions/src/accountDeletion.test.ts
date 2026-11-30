import { test } from 'node:test';
import assert from 'node:assert/strict';
import { OWN_POSTS, memoryPhotoPrefix, planCleanup } from './accountDeletion.js';

test('自分だけのペアはすべて消し、相手のいるペアは解除して自分の投稿を消し、解除済みのペアは自分の投稿だけ消す', () => {
  const plan = planCleanup('me', [
    { id: 'solo', members: ['me'], unpairedAt: null },
    { id: 'active', members: ['me', 'you'], unpairedAt: null },
    { id: 'activeNoField', members: ['you', 'me'], unpairedAt: undefined },
    { id: 'unpaired', members: ['me', 'you'], unpairedAt: new Date('2026-11-01T00:00:00Z') },
  ]);
  assert.deepEqual(plan, [
    { kind: 'deletePair', pairId: 'solo' },
    { kind: 'unpairAndRemoveMine', pairId: 'active' },
    { kind: 'unpairAndRemoveMine', pairId: 'activeNoField' },
    { kind: 'removeMine', pairId: 'unpaired' },
  ]);
});

test('自分が入っていないペア・形のおかしいペアには触らない', () => {
  const plan = planCleanup('me', [
    { id: 'others', members: ['a', 'b'], unpairedAt: null },
    { id: 'noMembers', members: 'me', unpairedAt: null },
    { id: '', members: ['me'], unpairedAt: null },
    { id: 'a/b', members: ['me'], unpairedAt: null },
  ]);
  assert.deepEqual(plan, []);
});

test('自分の投稿として消すのは、作った人の項目を持つコレクションだけ', () => {
  assert.deepEqual(
    OWN_POSTS.map((o) => `${o.collection}.${o.field}`),
    ['places.addedBy', 'plans.createdBy', 'memories.createdBy', 'specialDays.createdBy', 'answers.uid'],
  );
});

test('思い出の写真の置き場所はその思い出の下だけ。ID がおかしいと投げる', () => {
  assert.equal(memoryPhotoPrefix('p1', 'm1'), 'pairs/p1/memories/m1/');
  assert.throws(() => memoryPhotoPrefix('', 'm1'));
  assert.throws(() => memoryPhotoPrefix('p1', ''));
  assert.throws(() => memoryPhotoPrefix('p1', '../x'));
});
