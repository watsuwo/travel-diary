// firestore.rules のテスト。ペアの 2 人だけが読み書きでき、メンバーはアプリから変えられないこと。
import { after, before, beforeEach, describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import firebase from 'firebase/compat/app';
import 'firebase/compat/firestore';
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

  it('ペアのメンバーと招待コードはアプリから変えられない', async () => {
    await assertFails(db(ALICE).doc(`pairs/${PAIR}`).update({ members: [ALICE, EVE] }));
    await assertFails(db(ALICE).doc(`pairs/${PAIR}`).update({ inviteCode: 'ZZZ999' }));
    await assertSucceeds(db(ALICE).doc(`pairs/${PAIR}`).update({ startedOn: '2024-04-01' }));
    await assertSucceeds(db(ALICE).doc(`pairs/${PAIR}`).update({ [`names.${ALICE}`]: 'さき' }));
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

  describe('ペアの解除', () => {
    // テストの文書は compat の API (ctx.firestore()) で書くので、値も compat のものを使う
    const { FieldValue, Timestamp } = firebase.firestore;
    const serverTimestamp = () => FieldValue.serverTimestamp();
    const unpair = (uid, fields = {}) =>
      db(uid).doc(`pairs/${PAIR}`).update({ unpairedAt: serverTimestamp(), unpairedBy: uid, ...fields });

    it('ペアのどちらか一方だけで、サーバーの時刻で解除できる', async () => {
      await assertSucceeds(unpair(BOB));
    });

    it('ペアでない人・ログインしていない人は解除できない', async () => {
      await assertFails(unpair(EVE));
      await assertFails(db(null).doc(`pairs/${PAIR}`).update({ unpairedAt: serverTimestamp(), unpairedBy: 'x' }));
    });

    it('解除の時刻を端末の時刻で書いたり、解除した人を相手にしたりはできない', async () => {
      await assertFails(unpair(ALICE, { unpairedAt: Timestamp.fromDate(new Date('2020-01-01T00:00:00Z')) }));
      await assertFails(unpair(ALICE, { unpairedBy: BOB }));
      await assertFails(db(ALICE).doc(`pairs/${PAIR}`).update({ unpairedBy: ALICE }));
    });

    it('解除したあとは、解除の取り消しもペアの変更も、下のデータの書き込みもできない。読むことはできる', async () => {
      await assertSucceeds(db(ALICE).doc(`pairs/${PAIR}/places/p1`).set({ name: 'カフェ' }));
      await assertSucceeds(unpair(ALICE));
      for (const uid of [ALICE, BOB]) {
        const pair = db(uid).doc(`pairs/${PAIR}`);
        await assertFails(pair.update({ unpairedAt: null, unpairedBy: null }));
        await assertFails(pair.update({ unpairedAt: serverTimestamp(), unpairedBy: uid }));
        await assertFails(pair.update({ startedOn: '2024-04-02' }));
        await assertFails(db(uid).doc(`pairs/${PAIR}/places/p2`).set({ name: 'ラーメン' }));
        await assertFails(db(uid).doc(`pairs/${PAIR}/places/p1`).delete());
        await assertSucceeds(pair.get());
        await assertSucceeds(db(uid).doc(`pairs/${PAIR}/places/p1`).get());
      }
      await assertFails(db(EVE).doc(`pairs/${PAIR}/places/p1`).get());
    });

    it('抜けるときは、自分の情報の pairId を消せる', async () => {
      await assertSucceeds(db(ALICE).doc(`users/${ALICE}`).set({ pairId: PAIR }));
      await assertSucceeds(unpair(ALICE));
      await assertSucceeds(db(ALICE).doc(`users/${ALICE}`).update({ pairId: FieldValue.delete() }));
    });
  });

  describe('招待コード (invites)', () => {
    // アプリ (FirestoreAppRepository.createPair) と同じ形で、ペア・招待コード・自分のペアを 1 回で書く
    const createPair = (uid, pairId, code, invite = { pairId, createdBy: uid }) => {
      const fs = db(uid);
      const batch = fs.batch();
      batch.set(fs.doc(`pairs/${pairId}`), { members: [uid], names: { [uid]: 'え' }, startedOn: '2024-04-01', inviteCode: code });
      batch.set(fs.doc(`invites/${code}`), invite);
      batch.set(fs.doc(`users/${uid}`), { pairId }, { merge: true });
      return batch.commit();
    };

    it('ペアを作るときに、そのペアを指す招待コードを作れる', async () => {
      await assertSucceeds(createPair(EVE, 'new1', 'XYZ789'));
    });

    it('招待コードはだれも読めず、一覧もできない (作った本人・ペアの人でも)', async () => {
      await createPair(EVE, 'new1', 'XYZ789');
      for (const uid of [EVE, ALICE, null]) {
        await assertFails(db(uid).doc('invites/XYZ789').get());
        await assertFails(db(uid).collection('invites').get());
        await assertFails(db(uid).collection('invites').where('pairId', '==', 'new1').get());
      }
    });

    it('すでにあるコードは上書きできず、ペアも作られない', async () => {
      await createPair(EVE, 'new1', 'XYZ789');
      await assertFails(createPair(BOB, 'new2', 'XYZ789'));
      let exists;
      await env.withSecurityRulesDisabled(async (ctx) => {
        exists = (await ctx.firestore().doc('pairs/new2').get()).exists;
      });
      assert.equal(exists, false);
    });

    it('人のペアや、コードの違うペアを指す招待コードは作れない', async () => {
      // EVE が入っていないペア (ALICE と BOB のペア) を指す
      await assertFails(db(EVE).doc('invites/QQQ222').set({ pairId: PAIR, createdBy: EVE }));
      // ペアの inviteCode と違うコード
      await createPair(EVE, 'new1', 'XYZ789');
      await assertFails(db(EVE).doc('invites/QQQ333').set({ pairId: 'new1', createdBy: EVE }));
      // 作った人を偽る・余計な項目
      await assertFails(createPair(EVE, 'new3', 'RRR333', { pairId: 'new3', createdBy: ALICE }));
      await assertFails(createPair(EVE, 'new4', 'SSS444', { pairId: 'new4', createdBy: EVE, members: [EVE] }));
      // ログインしていない
      await assertFails(db(null).doc('invites/TTT555').set({ pairId: 'x', createdBy: 'x' }));
    });

    it('招待コードは消せない (使い終わったものは joinPair が消す)', async () => {
      await createPair(EVE, 'new1', 'XYZ789');
      await assertFails(db(EVE).doc('invites/XYZ789').delete());
    });
  });

  it('ルールにない場所は読めない', async () => {
    await assertFails(db(ALICE).doc('others/x').get());
  });
});
