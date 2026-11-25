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
      await assertSucceeds(db(uid).doc(`pairs/${PAIR}/specialDays/s1`).set({ kind: 'birthday', title: 'さき', date: '1999-05-04', createdBy: uid, yearly: true }));
      await assertSucceeds(db(uid).doc(`pairs/${PAIR}/specialDays/s1`).get());
    }
  });

  it('ペアでない人・ログインしていない人は読めも書けもしない', async () => {
    for (const uid of [EVE, null]) {
      await assertFails(db(uid).doc(`pairs/${PAIR}`).get());
      await assertFails(db(uid).doc(`pairs/${PAIR}/places/p1`).get());
      await assertFails(db(uid).doc(`pairs/${PAIR}/places/p1`).set({ name: 'x' }));
      await assertFails(db(uid).doc(`pairs/${PAIR}/specialDays/s1`).get());
      await assertFails(db(uid).doc(`pairs/${PAIR}/specialDays/s1`).set({ title: 'x' }));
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
        await assertFails(db(uid).doc(`pairs/${PAIR}/specialDays/s2`).set({ title: '誕生日' }));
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

  describe('「予定あり」の日 (busy)', () => {
    const { FieldValue } = firebase.firestore;
    const busy = (uid, owner = uid) => db(uid).doc(`pairs/${PAIR}/busy/${owner}`);
    const days = { days: ['2024-05-04', '2024-05-05'], updatedAt: FieldValue.serverTimestamp() };

    it('本人の分だけ書け・消せる。相手の分も読める', async () => {
      await assertSucceeds(busy(ALICE).set(days));
      await assertSucceeds(busy(BOB, ALICE).get());
      await assertFails(busy(BOB, ALICE).set(days));
      await assertFails(busy(BOB, ALICE).delete());
      await assertSucceeds(busy(ALICE).delete());
    });

    it('日付以外の項目 (予定の中身など) や、多すぎる日付は書けない', async () => {
      await assertFails(busy(ALICE).set({ ...days, titles: ['歯医者'] }));
      await assertFails(busy(ALICE).set({ days: '2024-05-04' }));
      await assertFails(busy(ALICE).set({ days: Array.from({ length: 401 }, (_, i) => `d${i}`) }));
    });

    it('ペアでない人は読めも書けもしない。解除したあとは書けない', async () => {
      await assertFails(busy(EVE).set(days));
      await assertFails(busy(EVE, ALICE).get());
      await assertSucceeds(
        db(ALICE).doc(`pairs/${PAIR}`).update({ unpairedAt: FieldValue.serverTimestamp(), unpairedBy: ALICE }),
      );
      await assertFails(busy(ALICE).set(days));
    });
  });

  describe('答え合わせの質問 (answers・questions)', () => {
    const { FieldValue } = firebase.firestore;
    const Q = 'q001';
    const answerRef = (uid, owner = uid, q = Q) => db(uid).doc(`pairs/${PAIR}/answers/${q}_${owner}`);
    const questionRef = (uid, q = Q) => db(uid).doc(`pairs/${PAIR}/questions/${q}`);
    const answerData = (uid, fields = {}) => ({
      questionId: Q,
      uid,
      text: '白浜の海',
      answeredAt: '2026-11-26T20:00:00.000',
      ...fields,
    });
    // アプリ (FirestoreAppRepository.answerQuestion) と同じ形で、答えと「だれがいつ答えたか」を 1 回で書く
    const answer = (uid, { data = answerData(uid), owner = uid, progress = { answeredOn: { [uid]: '2026-11-26' } } } = {}) => {
      const fs = db(uid);
      const batch = fs.batch();
      batch.set(fs.doc(`pairs/${PAIR}/answers/${Q}_${owner}`), data);
      batch.set(fs.doc(`pairs/${PAIR}/questions/${Q}`), progress, { merge: true });
      return batch.commit();
    };

    it('自分が答えるまで相手の答えは読めず、答えたら読める', async () => {
      await assertSucceeds(answer(ALICE));
      await assertSucceeds(answerRef(ALICE).get());
      await assertFails(answerRef(BOB, ALICE).get());
      // 相手が答えたことは読める
      const q = await assertSucceeds(questionRef(BOB).get());
      assert.deepEqual(Object.keys(q.data().answeredOn), [ALICE]);
      await assertSucceeds(answer(BOB));
      const a = await assertSucceeds(answerRef(BOB, ALICE).get());
      assert.equal(a.data().text, '白浜の海');
    });

    it('答えの一覧は自分の分だけ読める', async () => {
      await assertSucceeds(answer(ALICE));
      await assertSucceeds(answer(BOB));
      const answers = db(BOB).collection(`pairs/${PAIR}/answers`);
      await assertSucceeds(answers.where('uid', '==', BOB).get());
      await assertFails(answers.get());
      await assertFails(answers.where('uid', '==', ALICE).get());
    });

    it('相手の名前で答えたり、ID と中身が食い違う答えや長すぎる答えを書いたりはできない', async () => {
      await assertFails(answer(BOB, { data: answerData(ALICE), owner: ALICE, progress: { answeredOn: { [ALICE]: '2026-11-26' } } }));
      await assertFails(answer(ALICE, { data: answerData(ALICE, { questionId: 'q002' }) }));
      await assertFails(answer(ALICE, { data: answerData(ALICE, { text: '' }) }));
      await assertFails(answer(ALICE, { data: answerData(ALICE, { text: 'あ'.repeat(201) }) }));
      await assertFails(answer(ALICE, { data: answerData(ALICE, { extra: 'x' }) }));
      await assertSucceeds(answer(ALICE, { data: answerData(ALICE, { text: 'あ'.repeat(200) }) }));
    });

    it('答えは書き直せず、消せない', async () => {
      await assertSucceeds(answer(ALICE));
      await assertFails(answerRef(ALICE).set(answerData(ALICE, { text: '別の答え' })));
      await assertFails(answerRef(ALICE).update({ text: '別の答え' }));
      await assertFails(answerRef(ALICE).delete());
    });

    it('「だれがいつ答えたか」は、答えといっしょに自分のキーだけ書ける', async () => {
      // 答えずに「答えた」にはできない
      await assertFails(questionRef(ALICE).set({ answeredOn: { [ALICE]: '2026-11-26' } }));
      // 相手のキーは書けない
      await assertFails(answer(ALICE, { progress: { answeredOn: { [ALICE]: '2026-11-26', [BOB]: '2026-11-26' } } }));
      await assertSucceeds(answer(ALICE));
      // あとから日付を書き換えたり、相手の分を消したりはできない
      await assertFails(questionRef(ALICE).set({ answeredOn: { [ALICE]: '2026-11-01' } }, { merge: true }));
      await assertSucceeds(answer(BOB));
      await assertFails(questionRef(ALICE).set({ answeredOn: { [ALICE]: '2026-11-26' } }));
      await assertFails(questionRef(ALICE).delete());
    });

    it('ペアでない人は読めも書けもしない。解除したあとは答えられない', async () => {
      await assertSucceeds(answer(ALICE));
      await assertFails(answerRef(EVE, ALICE).get());
      await assertFails(questionRef(EVE).get());
      await assertFails(answer(EVE));
      await assertSucceeds(
        db(ALICE).doc(`pairs/${PAIR}`).update({ unpairedAt: FieldValue.serverTimestamp(), unpairedBy: ALICE }),
      );
      await assertFails(answer(BOB));
      // 解除したあとも、自分の答えは書き出すために読める
      await assertSucceeds(answerRef(ALICE).get());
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
