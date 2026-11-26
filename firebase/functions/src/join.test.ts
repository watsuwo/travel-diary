import { test } from 'node:test';
import assert from 'node:assert/strict';
import { decideJoin, JoinError, parseJoinRequest } from './join.js';

const fails = (fn: () => unknown, code: string) =>
  assert.throws(fn, (e: unknown) => e instanceof JoinError && e.code === code);

test('コードは前後の空白を除いて大文字にそろえる。呼び名も前後の空白を除く', () => {
  assert.deepEqual(parseJoinRequest({ code: ' abc234 ', name: ' けんた ' }), {
    code: 'ABC234',
    name: 'けんた',
  });
});

test('形の違うコード・呼び名は受け付けない', () => {
  fails(() => parseJoinRequest(undefined), 'invalid-argument');
  fails(() => parseJoinRequest({ code: 123456, name: 'a' }), 'invalid-argument');
  // 長さ違い・読み間違えやすい文字 (0, O, 1, I, L)
  for (const code of ['ABC23', 'ABC2345', 'ABC230', 'ABCO23', 'ABC123', 'ABCI23', 'ABCL23']) {
    fails(() => parseJoinRequest({ code, name: 'けんた' }), 'invalid-argument');
  }
  fails(() => parseJoinRequest({ code: 'ABC234', name: '  ' }), 'invalid-argument');
  fails(() => parseJoinRequest({ code: 'ABC234', name: 'あ'.repeat(41) }), 'invalid-argument');
  assert.doesNotThrow(() => parseJoinRequest({ code: 'ABC234', name: 'あ'.repeat(40) }));
});

const invite = { pairId: 'pair1' };
const waiting = { members: ['alice'] };

test('相手が 1 人で待っているペアに加われる', () => {
  assert.deepEqual(decideJoin({ uid: 'bob', invite, pair: waiting, user: undefined }), {
    kind: 'join',
    pairId: 'pair1',
  });
});

test('コードがない・ペアがないときは見つからない', () => {
  fails(() => decideJoin({ uid: 'bob', invite: undefined, pair: undefined, user: undefined }), 'not-found');
  fails(() => decideJoin({ uid: 'bob', invite, pair: undefined, user: undefined }), 'not-found');
  fails(() => decideJoin({ uid: 'bob', invite: {}, pair: waiting, user: undefined }), 'not-found');
});

test('2 人そろったペアには加われない', () => {
  fails(
    () => decideJoin({ uid: 'eve', invite, pair: { members: ['alice', 'bob'] }, user: undefined }),
    'failed-precondition',
  );
});

test('自分のコードで自分のペアに加わろうとしても、メンバーは増やさない', () => {
  assert.deepEqual(decideJoin({ uid: 'alice', invite, pair: waiting, user: { pairId: 'pair1' } }), {
    kind: 'already-member',
    pairId: 'pair1',
  });
});

test('もう別のペアに入っている人は加われない', () => {
  fails(
    () => decideJoin({ uid: 'bob', invite, pair: waiting, user: { pairId: 'other' } }),
    'already-exists',
  );
  // users/{uid} はあるがペアがない (pairId がない) なら加われる
  assert.equal(decideJoin({ uid: 'bob', invite, pair: waiting, user: {} }).kind, 'join');
});

test('解除したペアの招待コードでは加われない (メンバーだった人も)', () => {
  const unpaired = { members: ['alice'], unpairedAt: new Date('2026-01-01T00:00:00Z') };
  fails(() => decideJoin({ uid: 'bob', invite, pair: unpaired, user: undefined }), 'not-found');
  fails(() => decideJoin({ uid: 'alice', invite, pair: unpaired, user: undefined }), 'not-found');
});

test('users の pairId を消していても、解除していない別のペアに入っていれば加われない', () => {
  // users/{uid}.pairId は本人が書き換えられるので、ペアの members から探した結果も見る
  fails(() => decideJoin({ uid: 'bob', invite, pair: waiting, user: {}, activePairIds: ['other'] }), 'already-exists');
  // 加わろうとしているペアそのものなら、やり直しとして通す
  assert.equal(decideJoin({ uid: 'alice', invite, pair: waiting, user: {}, activePairIds: ['pair1'] }).kind, 'already-member');
  // 解除したペアは activePairIds に入らない (index.ts が除く) ので、新しいペアに加われる
  assert.equal(decideJoin({ uid: 'bob', invite, pair: waiting, user: {}, activePairIds: [] }).kind, 'join');
});
