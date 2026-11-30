import { test } from 'node:test';
import assert from 'node:assert/strict';
import { decideJoin, INVITE_TTL_MS, JoinError, parseJoinRequest } from './join.js';

const fails = (fn: () => unknown, code: string) =>
  assert.throws(fn, (e: unknown) => e instanceof JoinError && e.code === code);

test('コードは空白と 5 文字ずつの区切り (-) を除いて大文字にそろえる。呼び名も前後の空白を除く', () => {
  assert.deepEqual(parseJoinRequest({ code: ' abcde-23456 ', name: ' けんた ' }), {
    code: 'ABCDE23456',
    name: 'けんた',
  });
  assert.equal(parseJoinRequest({ code: 'ABCDE 23456', name: 'a' }).code, 'ABCDE23456');
});

test('形の違うコード・呼び名は受け付けない', () => {
  fails(() => parseJoinRequest(undefined), 'invalid-argument');
  fails(() => parseJoinRequest({ code: 123456, name: 'a' }), 'invalid-argument');
  // 長さ違い・読み間違えやすい文字 (0, O, 1, I, L)
  for (const code of ['ABCDE2345', 'ABCDE234567', 'ABCDE23450', 'ABCDO23456', 'ABCDE12345', 'ABCDI23456', 'ABCDL23456', 'ABC234']) {
    fails(() => parseJoinRequest({ code, name: 'けんた' }), 'invalid-argument');
  }
  fails(() => parseJoinRequest({ code: 'ABCDE23456', name: '  ' }), 'invalid-argument');
  fails(() => parseJoinRequest({ code: 'ABCDE23456', name: 'あ'.repeat(41) }), 'invalid-argument');
  assert.doesNotThrow(() => parseJoinRequest({ code: 'ABCDE23456', name: 'あ'.repeat(40) }));
});

const invite = { pairId: 'pair1' };
const now = new Date('2026-11-27T12:00:00Z');
/** 入力したコードと、きのう作った招待コード。 */
const fresh = { code: 'ABCDE23456', inviteCreatedAt: new Date(now.getTime() - 24 * 60 * 60 * 1000), now };
const waiting = { members: ['alice'], inviteCode: 'ABCDE23456' };

test('相手が 1 人で待っているペアに加われる', () => {
  assert.deepEqual(decideJoin({ ...fresh, uid: 'bob', invite, pair: waiting, user: undefined }), {
    kind: 'join',
    pairId: 'pair1',
  });
});

test('コードがない・ペアがないときは見つからない', () => {
  fails(() => decideJoin({ ...fresh, uid: 'bob', invite: undefined, pair: undefined, user: undefined }), 'not-found');
  fails(() => decideJoin({ ...fresh, uid: 'bob', invite, pair: undefined, user: undefined }), 'not-found');
  fails(() => decideJoin({ ...fresh, uid: 'bob', invite: {}, pair: waiting, user: undefined }), 'not-found');
});

test('2 人そろったペアには加われない', () => {
  fails(
    () => decideJoin({ ...fresh, uid: 'eve', invite, pair: { members: ['alice', 'bob'], inviteCode: 'ABCDE23456' }, user: undefined }),
    'failed-precondition',
  );
});

test('自分のコードで自分のペアに加わろうとしても、メンバーは増やさない', () => {
  assert.deepEqual(decideJoin({ ...fresh, uid: 'alice', invite, pair: waiting, user: { pairId: 'pair1' } }), {
    kind: 'already-member',
    pairId: 'pair1',
  });
});

test('もう別のペアに入っている人は加われない', () => {
  fails(
    () => decideJoin({ ...fresh, uid: 'bob', invite, pair: waiting, user: { pairId: 'other' } }),
    'already-exists',
  );
  // users/{uid} はあるがペアがない (pairId がない) なら加われる
  assert.equal(decideJoin({ ...fresh, uid: 'bob', invite, pair: waiting, user: {} }).kind, 'join');
});

test('解除したペアの招待コードでは加われない (メンバーだった人も)', () => {
  const unpaired = { members: ['alice'], inviteCode: 'ABCDE23456', unpairedAt: new Date('2026-01-01T00:00:00Z') };
  fails(() => decideJoin({ ...fresh, uid: 'bob', invite, pair: unpaired, user: undefined }), 'not-found');
  fails(() => decideJoin({ ...fresh, uid: 'alice', invite, pair: unpaired, user: undefined }), 'not-found');
});

test('users の pairId を消していても、解除していない別のペアに入っていれば加われない', () => {
  // users/{uid}.pairId は本人が書き換えられるので、ペアの members から探した結果も見る
  fails(() => decideJoin({ ...fresh, uid: 'bob', invite, pair: waiting, user: {}, activePairIds: ['other'] }), 'already-exists');
  // 加わろうとしているペアそのものなら、やり直しとして通す
  assert.equal(decideJoin({ ...fresh, uid: 'alice', invite, pair: waiting, user: {}, activePairIds: ['pair1'] }).kind, 'already-member');
  // 解除したペアは activePairIds に入らない (index.ts が除く) ので、新しいペアに加われる
  assert.equal(decideJoin({ ...fresh, uid: 'bob', invite, pair: waiting, user: {}, activePairIds: [] }).kind, 'join');
});

test('作ってから 24 時間を過ぎた招待コードでは加われない (メンバーのやり直しは通す)', () => {
  const at = (ms: number) => ({ ...fresh, inviteCreatedAt: new Date(now.getTime() - ms) });
  assert.equal(decideJoin({ ...at(INVITE_TTL_MS), uid: 'bob', invite, pair: waiting, user: undefined }).kind, 'join');
  fails(() => decideJoin({ ...at(INVITE_TTL_MS + 1), uid: 'bob', invite, pair: waiting, user: undefined }), 'permission-denied');
  fails(() => decideJoin({ ...fresh, inviteCreatedAt: undefined, uid: 'bob', invite, pair: waiting, user: undefined }), 'permission-denied');
  assert.equal(
    decideJoin({ ...at(INVITE_TTL_MS + 1), uid: 'alice', invite, pair: waiting, user: { pairId: 'pair1' } }).kind,
    'already-member',
  );
});

test('発行し直す前の古い招待コードでは加われない (消しそこねて残っていても)', () => {
  fails(() => decideJoin({ ...fresh, code: 'OLD234', uid: 'bob', invite, pair: waiting, user: undefined }), 'not-found');
  fails(() => decideJoin({ ...fresh, uid: 'bob', invite, pair: { members: ['alice'] }, user: undefined }), 'not-found');
});
