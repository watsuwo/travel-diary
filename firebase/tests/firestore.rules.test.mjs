// firestore.rules のテスト。ペアの 2 人だけが読み書きでき、メンバーはアプリから変えられないこと。
import { after, before, beforeEach, describe, it } from 'node:test';
import { assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { ALICE, BOB, EVE, PAIR, seedPair, setup } from './helpers.mjs';

describe('firestore.rules', () => {
  let env;
  before(async () => {
    env = await setup();
  });
  after(async () => {
    await env.cleanup();
  });
  beforeEach(async () => {
    await env.clearFirestore();
    await seedPair(env);
  });

  const db = (uid) => (uid ? env.authenticatedContext(uid) : env.unauthenticatedContext()).firestore();

  it('ペアの 2 人は、ペアと下のデータを読み書きできる', async () => {
    for (const uid of [ALICE, BOB]) {
      await assertSucceeds(db(uid).doc(`pairs/${PAIR}`).get());
      await assertSucceeds(db(uid).doc(`pairs/${PAIR}/places/p1`).set({ name: 'カフェ', by: uid }));
      await assertSucceeds(db(uid).doc(`pairs/${PAIR}/places/p1`).get());
    }
  });

  it('ペアでない人・ログインしていない人は読めも書けもしない', async () => {
    for (const uid of [EVE, null]) {
      await assertFails(db(uid).doc(`pairs/${PAIR}`).get());
      await assertFails(db(uid).doc(`pairs/${PAIR}/places/p1`).get());
      await assertFails(db(uid).doc(`pairs/${PAIR}/places/p1`).set({ name: 'x' }));
    }
  });

  it('ペアのメンバーはアプリから変えられない', async () => {
    await assertFails(db(ALICE).doc(`pairs/${PAIR}`).update({ members: [ALICE, EVE] }));
    await assertSucceeds(db(ALICE).doc(`pairs/${PAIR}`).update({ startedOn: '2024-04-01' }));
    await assertFails(db(ALICE).doc(`pairs/${PAIR}`).delete());
  });

  it('ペアは自分だけが入った形でしか作れない', async () => {
    await assertSucceeds(db(EVE).doc('pairs/new1').set({ members: [EVE] }));
    await assertFails(db(EVE).doc('pairs/new2').set({ members: [EVE, ALICE] }));
  });

  it('ユーザーの情報は本人だけ', async () => {
    await assertSucceeds(db(ALICE).doc(`users/${ALICE}`).set({ name: 'さき' }));
    await assertFails(db(BOB).doc(`users/${ALICE}`).get());
  });

  it('ルールにない場所は読めない', async () => {
    await assertFails(db(ALICE).doc('others/x').get());
  });
});
