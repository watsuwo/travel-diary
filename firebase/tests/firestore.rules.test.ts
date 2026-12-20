// firestore.rules のテスト。ペアの 2 人だけが読み書きでき、メンバーはアプリから変えられないこと。
import { after, before, beforeEach, describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { assertFails, assertSucceeds, type RulesTestEnvironment } from '@firebase/rules-unit-testing';
import 'firebase/compat/firestore';
import { ALICE, BOB, EVE, PAIR, firebase, seedPair, setup } from './helpers.ts';

// アプリ (lib/domain/models.dart の toJson) と同じ形の文書。作った時刻と直した時刻はサーバーの時刻
const place = (by: string, extra: Record<string, unknown> = {}) => ({
  name: 'カフェ', tag: 'food', addedBy: by, createdAt: now(), updatedAt: now(), url: '', address: '', lat: null, lng: null, ...extra,
});
const plan = (by: string, extra: Record<string, unknown> = {}) => ({
  title: '水族館', date: '2024-05-04', endDate: '2024-05-04', createdBy: by, createdAt: now(), updatedAt: now(), placeIds: [], address: '', ...extra,
});
const memory = (by: string, extra: Record<string, unknown> = {}) => ({
  title: '水族館', date: '2024-05-04', endDate: '2024-05-04', createdBy: by, createdAt: now(), updatedAt: now(), planId: null, photos: [], ...extra,
});
const specialDay = (by: string, extra: Record<string, unknown> = {}) => ({
  kind: 'birthday', title: 'さき', date: '1999-05-04', createdBy: by, createdAt: now(), updatedAt: now(), yearly: true, ...extra,
});
// コレクションごとの、ペアの人なら書ける文書 (ペアでない人で失敗するのが、形のせいでないように)
const validDoc = (c: string, uid: string): Record<string, unknown> =>
  ({
    places: place(uid), plans: plan(uid), memories: memory(uid), specialDays: specialDay(uid), proposals: { title: 'x' },
    busy: { days: ['2024-05-04'] },
    answers: { questionId: 'q001', uid, text: 'こたえ', answeredAt: '2024-05-01T10:00:00.000' },
    questions: { answeredOn: { [uid]: '2024-05-01' } },
  })[c]!;
const now = () => firebase.firestore.FieldValue.serverTimestamp();
const newPair = (uid: string, extra: Record<string, unknown> = {}) => ({
  members: [uid], names: { [uid]: 'え' }, startedOn: '2024-04-01', inviteCode: 'XYZ789ABCD', inviteIssuedAt: now(), ...extra,
});

describe('firestore.rules', () => {
  let env: RulesTestEnvironment;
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

  const db = (uid: string | null) => (uid ? env.authenticatedContext(uid) : env.unauthenticatedContext()).firestore();

  it('ペアの 2 人は、ペアと下のデータを読み書きできる', async () => {
    for (const uid of [ALICE, BOB]) {
      await assertSucceeds(db(uid).doc(`pairs/${PAIR}`).get());
      await assertSucceeds(db(uid).doc(`pairs/${PAIR}/places/${uid}`).set(place(uid)));
      await assertSucceeds(db(uid).doc(`pairs/${PAIR}/places/${uid}`).get());
      await assertSucceeds(db(uid).doc(`pairs/${PAIR}/plans/${uid}`).set(plan(uid)));
      await assertSucceeds(db(uid).doc(`pairs/${PAIR}/memories/${uid}`).set(memory(uid)));
      await assertSucceeds(db(uid).doc(`pairs/${PAIR}/specialDays/${uid}`).set(specialDay(uid)));
      await assertSucceeds(db(uid).doc(`pairs/${PAIR}/specialDays/${uid}`).get());
    }
    // 相手が作ったものも直せる (作った人はそのまま)
    await assertSucceeds(db(BOB).doc(`pairs/${PAIR}/specialDays/${ALICE}`).update({ title: 'さきちゃん', updatedAt: now() }));
    await assertSucceeds(db(BOB).doc(`pairs/${PAIR}/places/${ALICE}`).update({ name: '海辺のカフェ', updatedAt: now() }));
    // 相手が作ったものも消せる
    await assertSucceeds(db(BOB).doc(`pairs/${PAIR}/plans/${ALICE}`).delete());
  });

  it('ペアでない人・ログインしていない人は読めも書けもしない', async () => {
    for (const uid of [EVE, null]) {
      await assertFails(db(uid).doc(`pairs/${PAIR}`).get());
      await assertFails(db(uid).doc(`pairs/${PAIR}/places/p1`).get());
      await assertFails(db(uid).doc(`pairs/${PAIR}/places/p1`).set(place(uid ?? 'x')));
      await assertFails(db(uid).doc(`pairs/${PAIR}/specialDays/s1`).get());
      await assertFails(db(uid).doc(`pairs/${PAIR}/specialDays/s1`).set(specialDay(uid ?? 'x')));
    }
  });

  it('ペアのメンバーと招待コードはアプリから変えられない', async () => {
    await assertFails(db(ALICE).doc(`pairs/${PAIR}`).update({ members: [ALICE, EVE] }));
    await assertFails(db(ALICE).doc(`pairs/${PAIR}`).update({ inviteCode: 'ZZZ999ABCD' }));
    await assertSucceeds(db(ALICE).doc(`pairs/${PAIR}`).update({ startedOn: '2024-04-01' }));
    await assertSucceeds(db(ALICE).doc(`pairs/${PAIR}`).update({ [`names.${ALICE}`]: 'さき' }));
    await assertFails(db(ALICE).doc(`pairs/${PAIR}`).delete());
  });

  it('ペアは自分だけが入った形でしか作れない', async () => {
    await assertSucceeds(db(EVE).doc('pairs/new1aaaaaaaaaaaaaaaa').set(newPair(EVE)));
    // 付き合った日は、はじめは入れなくてよい (入れるなら日付の形)
    const { startedOn: _omit, ...noDay } = newPair(EVE);
    await assertSucceeds(db(EVE).doc('pairs/new2aaaaaaaaaaaaaaaa').set(noDay));
    await assertFails(db(EVE).doc('pairs/new3aaaaaaaaaaaaaaaa').set(newPair(EVE, { startedOn: 'きのう' })));
    // ID はアプリの newId() と同じ形 (英小文字と数字 20 文字) だけ。記号から始まる ID で、ID の順に読む定期の処理の先頭に並べられないように
    for (const id of ['!0000000000000000000', 'short', 'A'.repeat(20), 'a'.repeat(21)]) {
      await assertFails(db(EVE).doc(`pairs/${id}`).set(newPair(EVE)));
    }
    await assertFails(db(EVE).doc('pairs/new2aaaaaaaaaaaaaaaa').set(newPair(EVE, { members: [EVE, ALICE] })));
  });

  it('ユーザーの情報は本人だけ', async () => {
    await assertSucceeds(db(ALICE).doc(`users/${ALICE}`).set({ notifications: { lang: 'ja' } }));
    await assertFails(db(BOB).doc(`users/${ALICE}`).get());
  });

  describe('ペアの解除', () => {
    // テストの文書は compat の API (ctx.firestore()) で書くので、値も compat のものを使う
    const { FieldValue, Timestamp } = firebase.firestore;
    const serverTimestamp = () => FieldValue.serverTimestamp();
    const unpair = (uid: string, fields: Record<string, unknown> = {}) =>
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
      await assertSucceeds(db(ALICE).doc(`pairs/${PAIR}/places/p1`).set(place(ALICE)));
      await assertSucceeds(unpair(ALICE));
      for (const uid of [ALICE, BOB]) {
        const pair = db(uid).doc(`pairs/${PAIR}`);
        await assertFails(pair.update({ unpairedAt: null, unpairedBy: null }));
        await assertFails(pair.update({ unpairedAt: serverTimestamp(), unpairedBy: uid }));
        await assertFails(pair.update({ startedOn: '2024-04-02' }));
        await assertFails(db(uid).doc(`pairs/${PAIR}/places/p2`).set(place(uid, { name: 'ラーメン' })));
        await assertFails(db(uid).doc(`pairs/${PAIR}/places/p1`).delete());
        await assertFails(db(uid).doc(`pairs/${PAIR}/specialDays/s2`).set(specialDay(uid)));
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
    const busy = (uid: string, owner = uid) => db(uid).doc(`pairs/${PAIR}/busy/${owner}`);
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
    const answerRef = (uid: string, owner = uid, q = Q) => db(uid).doc(`pairs/${PAIR}/answers/${q}_${owner}`);
    const questionRef = (uid: string, q = Q) => db(uid).doc(`pairs/${PAIR}/questions/${q}`);
    const answerData = (uid: string, fields: Record<string, unknown> = {}) => ({
      questionId: Q,
      uid,
      text: '白浜の海',
      answeredAt: '2026-11-26T20:00:00.000',
      ...fields,
    });
    // アプリ (FirestoreAppRepository.answerQuestion) と同じ形で、答えと「だれがいつ答えたか」を 1 回で書く
    const answer = (
      uid: string,
      { data = answerData(uid), owner = uid, progress = { answeredOn: { [uid]: '2026-11-26' } } }: { data?: Record<string, unknown>; owner?: string; progress?: Record<string, unknown> } = {},
    ) => {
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
      assert.deepEqual(Object.keys(q.data()!.answeredOn), [ALICE]);
      await assertSucceeds(answer(BOB));
      const a = await assertSucceeds(answerRef(BOB, ALICE).get());
      assert.equal(a.data()!.text, '白浜の海');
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
    const createPair = (uid: string, pairId: string, code: string, invite: Record<string, unknown> = { pairId, createdBy: uid }) => {
      const fs = db(uid);
      const batch = fs.batch();
      batch.set(fs.doc(`pairs/${pairId}`), newPair(uid, { inviteCode: code }));
      batch.set(fs.doc(`invites/${code}`), invite);
      batch.set(fs.doc(`users/${uid}`), { pairId }, { merge: true });
      return batch.commit();
    };

    it('ペアを作るときに、そのペアを指す招待コードを作れる', async () => {
      await assertSucceeds(createPair(EVE, 'new1aaaaaaaaaaaaaaaa', 'XYZ789ABCD'));
    });

    it('招待コードはだれも読めず、一覧もできない (作った本人・ペアの人でも)', async () => {
      await createPair(EVE, 'new1aaaaaaaaaaaaaaaa', 'XYZ789ABCD');
      for (const uid of [EVE, ALICE, null]) {
        await assertFails(db(uid).doc('invites/XYZ789ABCD').get());
        await assertFails(db(uid).collection('invites').get());
        await assertFails(db(uid).collection('invites').where('pairId', '==', 'new1aaaaaaaaaaaaaaaa').get());
      }
    });

    it('すでにあるコードは上書きできず、ペアも作られない', async () => {
      await createPair(EVE, 'new1aaaaaaaaaaaaaaaa', 'XYZ789ABCD');
      await assertFails(createPair(BOB, 'new2aaaaaaaaaaaaaaaa', 'XYZ789ABCD'));
      let exists;
      await env.withSecurityRulesDisabled(async (ctx) => {
        exists = (await ctx.firestore().doc('pairs/new2aaaaaaaaaaaaaaaa').get()).exists;
      });
      assert.equal(exists, false);
    });

    it('人のペアや、コードの違うペアを指す招待コードは作れない', async () => {
      // EVE が入っていないペア (ALICE と BOB のペア) を指す
      await assertFails(db(EVE).doc('invites/QQQ222').set({ pairId: PAIR, createdBy: EVE }));
      // ペアの inviteCode と違うコード
      await createPair(EVE, 'new1aaaaaaaaaaaaaaaa', 'XYZ789ABCD');
      await assertFails(db(EVE).doc('invites/QQQ333').set({ pairId: 'new1aaaaaaaaaaaaaaaa', createdBy: EVE }));
      // 作った人を偽る・余計な項目
      await assertFails(createPair(EVE, 'new3', 'RRR333', { pairId: 'new3', createdBy: ALICE }));
      await assertFails(createPair(EVE, 'new4', 'SSS444', { pairId: 'new4', createdBy: EVE, members: [EVE] }));
      // ログインしていない
      await assertFails(db(null).doc('invites/TTT555').set({ pairId: 'x', createdBy: 'x' }));
    });

    it('いまのコードは消せない (使い終わったものは joinPair が消す)', async () => {
      await createPair(EVE, 'new1aaaaaaaaaaaaaaaa', 'XYZ789ABCD');
      await assertFails(db(EVE).doc('invites/XYZ789ABCD').delete());
    });

    // アプリ (FirestoreAppRepository.reissueInviteCode) と同じ形で、新しいコードを作り、ペアを書き換え、古いコードを消す
    const reissue = (
      uid: string,
      pairId: string,
      oldCode: string,
      code: string,
      { pair = {}, invite = { pairId, createdBy: uid }, deleteOld = true }: { pair?: Record<string, unknown>; invite?: Record<string, unknown>; deleteOld?: boolean } = {},
    ) => {
      const fs = db(uid);
      const batch = fs.batch();
      batch.set(fs.doc(`invites/${code}`), invite);
      batch.update(fs.doc(`pairs/${pairId}`), { inviteCode: code, inviteIssuedAt: now(), ...pair });
      if (deleteOld) batch.delete(fs.doc(`invites/${oldCode}`));
      return batch.commit();
    };

    it('相手が加わる前なら、招待コードを発行し直せる (古いコードも消える)', async () => {
      await createPair(EVE, 'new1aaaaaaaaaaaaaaaa', 'XYZ789ABCD');
      await assertSucceeds(reissue(EVE, 'new1aaaaaaaaaaaaaaaa', 'XYZ789ABCD', 'NEW234ABCD'));
      await env.withSecurityRulesDisabled(async (ctx) => {
        const fs = ctx.firestore();
        assert.equal((await fs.doc('pairs/new1aaaaaaaaaaaaaaaa').get()).get('inviteCode'), 'NEW234ABCD');
        assert.equal((await fs.doc('invites/NEW234ABCD').get()).get('pairId'), 'new1aaaaaaaaaaaaaaaa');
        assert.equal((await fs.doc('invites/XYZ789ABCD').get()).exists, false);
      });
    });

    it('発行し直しは、決まった形でしか行えない', async () => {
      await createPair(EVE, 'new1aaaaaaaaaaaaaaaa', 'XYZ789ABCD');
      // 索引を作らずにペアのコードだけ変える
      await assertFails(db(EVE).doc('pairs/new1aaaaaaaaaaaaaaaa').update({ inviteCode: 'NEW234ABCD', inviteIssuedAt: now() }));
      // 時刻を端末の値にする・時刻だけ変える
      await assertFails(reissue(EVE, 'new1aaaaaaaaaaaaaaaa', 'XYZ789ABCD', 'NEW234ABCD', { pair: { inviteIssuedAt: new Date('2030-01-01') } }));
      await assertFails(db(EVE).doc('pairs/new1aaaaaaaaaaaaaaaa').update({ inviteIssuedAt: now() }));
      // 形の違うコード
      await assertFails(reissue(EVE, 'new1aaaaaaaaaaaaaaaa', 'XYZ789ABCD', 'new234abcd'));
      // 人のペアを指す索引
      await assertFails(reissue(EVE, 'new1aaaaaaaaaaaaaaaa', 'XYZ789ABCD', 'NEW234ABCD', { invite: { pairId: PAIR, createdBy: EVE } }));
    });

    it('相手が加わったあとや、解除したあとは、招待コードを発行し直せない', async () => {
      await createPair(EVE, 'new1aaaaaaaaaaaaaaaa', 'XYZ789ABCD');
      await env.withSecurityRulesDisabled(async (ctx) => {
        await ctx.firestore().doc('pairs/new1aaaaaaaaaaaaaaaa').update({ members: [EVE, BOB] });
      });
      await assertFails(reissue(EVE, 'new1aaaaaaaaaaaaaaaa', 'XYZ789ABCD', 'NEW234ABCD'));
      await assertFails(reissue(BOB, 'new1aaaaaaaaaaaaaaaa', 'XYZ789ABCD', 'NEW234ABCD'));

      await createPair(ALICE, 'new2aaaaaaaaaaaaaaaa', 'AAA222BCDE');
      await env.withSecurityRulesDisabled(async (ctx) => {
        await ctx.firestore().doc('pairs/new2aaaaaaaaaaaaaaaa').update({ unpairedAt: new Date(), unpairedBy: ALICE });
      });
      await assertFails(reissue(ALICE, 'new2aaaaaaaaaaaaaaaa', 'AAA222BCDE', 'NEW345BCDE'));
    });

    it('人の招待コードは消せない', async () => {
      await createPair(EVE, 'new1aaaaaaaaaaaaaaaa', 'XYZ789ABCD');
      await reissue(EVE, 'new1aaaaaaaaaaaaaaaa', 'XYZ789ABCD', 'NEW234ABCD', { deleteOld: false });
      // 古いコードでも、作った人でなければ消せない
      await assertFails(db(ALICE).doc('invites/XYZ789ABCD').delete());
      await assertSucceeds(db(EVE).doc('invites/XYZ789ABCD').delete());
    });
  });

  // 他の人 (ペアでない人・別のペアの人・ログインしていない人) から、ペアのデータが見えないこと。
  // 1 件ずつ読む (get) だけでなく、一覧・全体の検索 (collectionGroup)・ほかの人の users も確かめる
  describe('他の人のデータは見えない', () => {
    // アプリがペアの下に置くもの (firestore_app_repository.dart の先頭の一覧)
    const COLLECTIONS = ['places', 'plans', 'memories', 'specialDays', 'busy', 'answers', 'questions'];
    const OTHER = 'pair2';

    beforeEach(async () => {
      await env.withSecurityRulesDisabled(async (ctx) => {
        const fs = ctx.firestore();
        await fs.doc(`users/${ALICE}`).set({ pairId: PAIR });
        await fs.doc(`users/${BOB}`).set({ pairId: PAIR });
        for (const c of COLLECTIONS) {
          await fs.doc(`pairs/${PAIR}/${c}/d1`).set({ uid: ALICE, questionId: 'q001', name: 'ふたりだけのもの' });
        }
        // EVE は別のペアに入っている (どのペアにも入っていない人より、取り違えが起きやすい)
        await fs.doc(`pairs/${OTHER}`).set({ members: [EVE] });
        await fs.doc(`users/${EVE}`).set({ pairId: OTHER });
        await fs.doc(`pairs/${OTHER}/places/e1`).set({ name: 'イブの場所' });
      });
    });

    it('ペアの下のどの文書も、1 件ずつ読めない', async () => {
      for (const uid of [EVE, null]) {
        await assertFails(db(uid).doc(`pairs/${PAIR}`).get());
        for (const c of COLLECTIONS) {
          await assertFails(db(uid).doc(`pairs/${PAIR}/${c}/d1`).get()); // ${uid} が ${c} を読めた
        }
      }
    });

    it('ペアの下のどの一覧も読めない', async () => {
      for (const uid of [EVE, null]) {
        for (const c of COLLECTIONS) {
          await assertFails(db(uid).collection(`pairs/${PAIR}/${c}`).get()); // ${uid} が ${c} の一覧を読めた
        }
      }
    });

    it('ペアの一覧・ユーザーの一覧は、だれも読めない (ペアの人でも)', async () => {
      for (const uid of [ALICE, EVE, null]) {
        await assertFails(db(uid).collection('pairs').get());
        await assertFails(db(uid).collection('users').get());
      }
      // 自分が入っているペアを検索で探すこともできない (アプリは users/{uid} の pairId から読む)
      await assertFails(db(EVE).collection('pairs').where('members', 'array-contains', ALICE).get());
    });

    it('ペアをまたいで集める検索 (collectionGroup) は、だれもできない (ペアの人でも)', async () => {
      for (const uid of [ALICE, EVE, null]) {
        for (const c of COLLECTIONS) {
          await assertFails(db(uid).collectionGroup(c).get()); // ${uid} が ${c} をペアをまたいで集められた
        }
      }
    });

    it('ほかの人の users は、ペアの相手でも読めず書けない (入っているペアがわからないように)', async () => {
      await assertFails(db(BOB).doc(`users/${ALICE}`).get());
      await assertFails(db(EVE).doc(`users/${ALICE}`).get());
      await assertFails(db(null).doc(`users/${ALICE}`).get());
      // 人の users の pairId を書き換えて、そのペアに入り込むこともできない
      await assertFails(db(EVE).doc(`users/${ALICE}`).set({ pairId: OTHER }));
    });

    it('自分の users の pairId を人のペアにはできず、そのペアも読めない', async () => {
      await assertFails(db(EVE).doc(`users/${EVE}`).set({ pairId: PAIR }));
      await assertFails(db(EVE).doc(`users/${EVE}`).update({ pairId: PAIR }));
      await assertFails(db(EVE).doc(`pairs/${PAIR}`).get());
      await assertFails(db(EVE).collection(`pairs/${PAIR}/places`).get());
    });

    it('ペアの人も、別のペアのデータは読めない', async () => {
      await assertFails(db(ALICE).doc(`pairs/${OTHER}`).get());
      await assertFails(db(ALICE).doc(`pairs/${OTHER}/places/e1`).get());
      await assertFails(db(ALICE).collection(`pairs/${OTHER}/places`).get());
      // 自分のペアのものは読める (上の失敗が、ルールが全部を拒んでいるせいでないことを確かめる)
      await assertSucceeds(db(ALICE).doc(`pairs/${PAIR}/places/d1`).get());
      await assertSucceeds(db(EVE).doc(`pairs/${OTHER}/places/e1`).get());
    });

    it('人のペアに書き込んだり、人のペアの文書を自分のペアに作ったりはできない', async () => {
      for (const c of COLLECTIONS) {
        await assertFails(db(EVE).doc(`pairs/${PAIR}/${c}/x`).set(validDoc(c, EVE))); // ${c} に書けた
        await assertFails(db(EVE).doc(`pairs/${PAIR}/${c}/d1`).delete()); // ${c} を消せた
      }
      // 人のペアの ID で、自分だけのペアを作り直すこともできない (すでにあるペアの上書きは update になる)
      await assertFails(db(EVE).doc(`pairs/${PAIR}`).set({ members: [EVE] }));
    });
  });

  describe('通知 (users/{uid} の下)', () => {
    const { FieldValue } = firebase.firestore;
    const device = (uid: string | null, owner: string | null = uid) => db(uid).doc(`users/${owner}/devices/token-1`);

    it('通知を受け取る端末は、本人だけが書け・読め・消せる', async () => {
      await assertSucceeds(device(ALICE).set({ platform: 'ios', updatedAt: FieldValue.serverTimestamp() }));
      await assertSucceeds(device(ALICE).get());
      for (const uid of [BOB, EVE, null]) {
        await assertFails(device(uid, ALICE).get());
        await assertFails(device(uid, ALICE).set({ platform: 'ios' }));
        await assertFails(device(uid, ALICE).delete());
      }
      await assertSucceeds(device(ALICE).delete());
    });

    it('端末には、決まった項目と決まった種類しか書けない', async () => {
      await assertFails(device(ALICE).set({ platform: 'ios', name: 'さきの iPhone' }));
      await assertFails(device(ALICE).set({ platform: 'web' }));
    });

    it('通知のまとめの状態と、ためた通知は、本人も読めず書けない (Cloud Functions だけが使う)', async () => {
      for (const c of ['notifyState', 'notifyQueue']) {
        await assertFails(db(ALICE).doc(`users/${ALICE}/${c}/x`).get());
        await assertFails(db(ALICE).doc(`users/${ALICE}/${c}/x`).set({ count: 1 }));
        await assertFails(db(BOB).collection(`users/${ALICE}/${c}`).get());
      }
    });

    it('通知の設定 (users/{uid}.notifications) は本人だけ。相手からは見えない', async () => {
      await assertSucceeds(db(ALICE).doc(`users/${ALICE}`).set({ notifications: { lang: 'ja', hideContent: true } }, { merge: true }));
      await assertFails(db(BOB).doc(`users/${ALICE}`).get());
    });

    it('通知を受け取るをオフにしたら、本人は通知の設定と端末を消せる。相手は消せない', async () => {
      await assertSucceeds(db(ALICE).doc(`users/${ALICE}`).set({ notifications: { lang: 'ja' } }, { merge: true }));
      await assertSucceeds(db(ALICE).doc(`users/${ALICE}/devices/fid1`).set({ platform: 'ios', updatedAt: now() }));
      await assertFails(db(BOB).doc(`users/${ALICE}`).set({ notifications: firebase.firestore.FieldValue.delete() }, { merge: true }));
      await assertFails(db(BOB).doc(`users/${ALICE}/devices/fid1`).delete());
      await assertSucceeds(db(ALICE).doc(`users/${ALICE}/devices/fid1`).delete());
      await assertSucceeds(db(ALICE).doc(`users/${ALICE}`).set({ notifications: firebase.firestore.FieldValue.delete() }, { merge: true }));
    });
  });

  // アプリを通さず、Firestore に直接書かれたとき (App-to-Backend 攻撃。docs/security.md)。
  // ペアの人でも、相手になりすましたり、決まった形でないものを書いたりはできない
  describe('ペアの中でのなりすまし・形の違う書き込み', () => {
    const ref = (uid: string, c: string, id: string) => db(uid).doc(`pairs/${PAIR}/${c}/${id}`);

    it('ルールにないコレクション (やめた proposals など) は、ペアの人でも読み書きできない', async () => {
      await assertFails(ref(ALICE, 'proposals', 'x').set({ title: '海辺のカフェ', createdBy: ALICE }));
      await assertFails(ref(ALICE, 'anything', 'x').set({ a: 1 }));
      await env.withSecurityRulesDisabled(async (ctx) => {
        await ctx.firestore().doc(`pairs/${PAIR}/proposals/old`).set({ title: '前のデータ', createdBy: BOB });
      });
      await assertFails(ref(ALICE, 'proposals', 'old').get());
      await assertFails(ref(ALICE, 'proposals', 'old').delete());
    });

    it('作った人 (addedBy・createdBy) を相手にして作れない', async () => {
      await assertFails(ref(ALICE, 'places', 'x').set(place(BOB)));
      await assertFails(ref(ALICE, 'plans', 'x').set(plan(BOB)));
      await assertFails(ref(ALICE, 'memories', 'x').set(memory(BOB)));
      await assertFails(ref(ALICE, 'specialDays', 'x').set(specialDay(BOB)));
      // 作った人の項目がないものも作れない
      const { addedBy: _a, ...noAuthor } = place(ALICE);
      await assertFails(ref(ALICE, 'places', 'x').set(noAuthor));
    });

    it('作った人をあとから書き換えられない', async () => {
      await assertSucceeds(ref(BOB, 'places', 'b').set(place(BOB)));
      await assertSucceeds(ref(BOB, 'memories', 'b').set(memory(BOB)));
      await assertSucceeds(ref(BOB, 'specialDays', 'b').set(specialDay(BOB)));
      await assertFails(ref(ALICE, 'places', 'b').update({ addedBy: ALICE, updatedAt: now() }));
      await assertFails(ref(ALICE, 'memories', 'b').update({ createdBy: ALICE, updatedAt: now() }));
      await assertFails(ref(ALICE, 'specialDays', 'b').update({ createdBy: ALICE, updatedAt: now() }));
      // 作った人はそのままで、中身だけ直すのは通る (上の失敗が、ルールが全部を拒んでいるせいでないことを確かめる)
      await assertSucceeds(ref(ALICE, 'places', 'b').update({ name: '直した', updatedAt: now() }));
    });

    it('個人の予定 (owner) は相手も読めるが、作る・直す・消すのは持ち主だけ', async () => {
      const FV = firebase.firestore.FieldValue;
      const touch = () => ({ updatedAt: now() });
      // 自分の個人の予定は作れる。相手の個人の予定としては作れない
      await assertSucceeds(ref(ALICE, 'plans', 'mine').set(plan(ALICE, { owner: ALICE })));
      await assertFails(ref(ALICE, 'plans', 'x').set(plan(ALICE, { owner: BOB })));
      await assertFails(ref(ALICE, 'plans', 'x').set(plan(ALICE, { owner: '' })));
      // 個人の予定には行きたい場所を付けない (おでかけに数えない)
      await assertFails(ref(ALICE, 'plans', 'x').set(plan(ALICE, { owner: ALICE, placeIds: ['p1'] })));
      await assertFails(ref(ALICE, 'plans', 'mine').update({ placeIds: ['p1'], ...touch() }));
      // 相手も読める
      await assertSucceeds(ref(BOB, 'plans', 'mine').get());
      // 相手は直せない・消せない・ふたりの予定に戻せない
      await assertFails(ref(BOB, 'plans', 'mine').update({ title: '直した', ...touch() }));
      await assertFails(ref(BOB, 'plans', 'mine').update({ owner: FV.delete(), ...touch() }));
      await assertFails(ref(BOB, 'plans', 'mine').update({ owner: BOB, ...touch() }));
      await assertFails(ref(BOB, 'plans', 'mine').delete());
      // 持ち主は直せる。ふたりの予定に戻すこともできる (lib/data/firestore_app_repository.dart の updatePlan と同じ項目)
      await assertSucceeds(
        ref(ALICE, 'plans', 'mine').update({
          title: '歯医者',
          date: '2024-05-11',
          endDate: '2024-05-11',
          placeIds: [],
          address: '',
          startTime: FV.delete(),
          owner: ALICE,
          ...touch(),
        }),
      );
      await assertSucceeds(ref(ALICE, 'plans', 'mine').update({ owner: FV.delete(), ...touch() }));
      // ふたりの予定は、どちらも自分の個人の予定にできる (相手の個人の予定にはできない)
      await assertFails(ref(ALICE, 'plans', 'mine').update({ owner: BOB, ...touch() }));
      await assertSucceeds(ref(BOB, 'plans', 'mine').update({ owner: BOB, ...touch() }));
      // 持ち主は消せる
      await assertSucceeds(ref(BOB, 'plans', 'mine').delete());
    });

    it('相手が作った予定・思い出も、アプリと同じ形で直せる (作った人は変えられない)', async () => {
      await assertSucceeds(ref(BOB, 'plans', 'b').set(plan(BOB)));
      await assertSucceeds(ref(BOB, 'memories', 'b').set(memory(BOB)));
      // lib/data/firestore_app_repository.dart の updatePlan・updateMemory と同じ項目 (直した時刻つき)
      const touch = () => ({ updatedAt: now() });
      await assertSucceeds(
        ref(ALICE, 'plans', 'b').update({ title: '鎌倉', date: '2024-05-11', endDate: '2024-05-11', placeIds: ['p1'], address: '鎌倉', ...touch() }),
      );
      await assertSucceeds(ref(ALICE, 'memories', 'b').update({ title: '鎌倉', date: '2024-05-11', endDate: '2024-05-11', placeIds: ['p1'], ...touch() }));
      // 開始時刻は "HH:mm" だけ。消すのは許す
      await assertSucceeds(ref(ALICE, 'plans', 'b').update({ startTime: '09:30', ...touch() }));
      await assertSucceeds(ref(ALICE, 'plans', 'b').update({ startTime: firebase.firestore.FieldValue.delete(), ...touch() }));
      await assertFails(ref(ALICE, 'plans', 'b').update({ startTime: '25:00', ...touch() }));
      await assertFails(ref(ALICE, 'plans', 'b').update({ startTime: '9:30', ...touch() }));
      await assertFails(ref(ALICE, 'plans', 'b').update({ startTime: 930, ...touch() }));
      await assertFails(ref(ALICE, 'plans', 'b').update({ createdBy: ALICE, ...touch() }));
      // やめた週末の案の項目 (3 か所・位置・案の ID) は、もう書けない
      await assertFails(ref(ALICE, 'plans', 'b').update({ suggestionId: '2024-05-11', ...touch() }));
      await assertFails(ref(ALICE, 'plans', 'b').update({ stops: [], lat: 35.68, lng: 139.8, ...touch() }));
      await assertFails(ref(ALICE, 'plans', 'b').update({ title: '', ...touch() }));
      // メモ (2026-12-20) は 1000 文字までの文字。消すのは許す
      await assertSucceeds(ref(ALICE, 'plans', 'b').update({ memo: '水着を持っていく', ...touch() }));
      await assertSucceeds(ref(ALICE, 'plans', 'b').update({ memo: 'あ'.repeat(1000), ...touch() }));
      await assertSucceeds(ref(ALICE, 'plans', 'b').update({ memo: firebase.firestore.FieldValue.delete(), ...touch() }));
      await assertFails(ref(ALICE, 'plans', 'b').update({ memo: 'あ'.repeat(1001), ...touch() }));
      await assertFails(ref(ALICE, 'plans', 'b').update({ memo: 1, ...touch() }));
      await assertSucceeds(ref(ALICE, 'plans', 'm').set(plan(ALICE, { memo: '10時に駅' })));
      // 前の 1 か所の形 (placeId・note) は、もう書けない
      await assertFails(ref(ALICE, 'plans', 'b').update({ placeId: 'p1', ...touch() }));
      await assertFails(ref(ALICE, 'plans', 'b').update({ note: 'めも', ...touch() }));
      await assertFails(ref(ALICE, 'memories', 'b').update({ placeId: 'p1', ...touch() }));
      await assertFails(ref(ALICE, 'memories', 'b').update({ note: 'めも', ...touch() }));
      // 予定の行く場所も何か所でも (placeIds)
      await assertSucceeds(ref(ALICE, 'plans', 'b').update({ placeIds: ['p1', 'p2'], ...touch() }));
      await assertSucceeds(ref(ALICE, 'plans', 'b').update({ placeIds: [], ...touch() }));
      await assertFails(ref(ALICE, 'plans', 'b').update({ placeIds: 'p1', ...touch() }));
      await assertFails(ref(ALICE, 'plans', 'b').update({ placeIds: [1], ...touch() }));
      await assertFails(ref(ALICE, 'plans', 'b').update({ placeIds: Array.from({ length: 31 }, (_, i) => `p${i}`), ...touch() }));
      await assertFails(ref(ALICE, 'memories', 'b').update({ date: '5月11日', ...touch() }));
      // 行った場所は何か所でも (placeIds)
      await assertSucceeds(ref(ALICE, 'memories', 'b').update({ placeIds: ['p1', 'p2'], ...touch() }));
      await assertFails(ref(ALICE, 'memories', 'b').update({ placeIds: 'p1', ...touch() }));
      await assertFails(ref(ALICE, 'memories', 'b').update({ placeIds: [1], ...touch() }));
      await assertFails(ref(ALICE, 'memories', 'b').update({ placeIds: Array.from({ length: 31 }, (_, i) => `p${i}`), ...touch() }));
      // 写真は、足したもの・外したものだけを書く (arrayUnion・arrayRemove)。1 回の書き込みで同じ項目を両方は書けないので、
      // アプリは 1 つの batch に 2 つの update を入れる (FirestoreAppRepository.updateMemory)。それがルールを通ること
      const FV = firebase.firestore.FieldValue;
      const photo = (n: string) => `pairs/${PAIR}/memories/b/${n}.jpg`;
      await assertSucceeds(ref(ALICE, 'memories', 'b').update({ photos: [photo('a'), photo('b')], ...touch() }));
      const fs = db(ALICE);
      const doc = fs.doc(`pairs/${PAIR}/memories/b`);
      const batch = fs.batch();
      batch.update(doc, { title: '鎌倉', date: '2024-05-11', placeIds: [], photos: FV.arrayUnion(photo('c')), ...touch() });
      batch.update(doc, { photos: FV.arrayRemove(photo('a')), ...touch() });
      await assertSucceeds(batch.commit());
      let after: unknown;
      await env.withSecurityRulesDisabled(async (ctx) => {
        after = (await ctx.firestore().doc(`pairs/${PAIR}/memories/b`).get()).get('photos');
      });
      assert.deepEqual(after, [photo('b'), photo('c')]);
    });

    it('相手の呼び名は書き換えられない (自分の分だけ)', async () => {
      await env.withSecurityRulesDisabled(async (ctx) => {
        await ctx.firestore().doc(`pairs/${PAIR}`).update({ names: { [ALICE]: 'さき', [BOB]: 'けんた' } });
      });
      await assertFails(db(ALICE).doc(`pairs/${PAIR}`).update({ [`names.${BOB}`]: 'にせもの' }));
      // 呼び名をまるごと置き換えて、相手の分を消すこともできない
      await assertFails(db(ALICE).doc(`pairs/${PAIR}`).update({ names: { [ALICE]: 'さき' } }));
      await assertSucceeds(db(ALICE).doc(`pairs/${PAIR}`).update({ [`names.${ALICE}`]: 'さき' }));
      await assertFails(db(ALICE).doc(`pairs/${PAIR}`).update({ [`names.${ALICE}`]: 'あ'.repeat(41) }));
      // 決まっていない項目は足せない
      await assertFails(db(ALICE).doc(`pairs/${PAIR}`).update({ admin: true }));
    });

    it('ペアは、相手の呼び名・解除の項目・形の違う招待コードを付けて作れない', async () => {
      await assertFails(db(EVE).doc('pairs/n1aaaaaaaaaaaaaaaaaa').set(newPair(EVE, { names: { [EVE]: 'え', [ALICE]: 'さき' } })));
      await assertFails(db(EVE).doc('pairs/n2aaaaaaaaaaaaaaaaaa').set(newPair(EVE, { unpairedAt: '2020-01-01', unpairedBy: EVE })));
      await assertFails(db(EVE).doc('pairs/n3aaaaaaaaaaaaaaaaaa').set(newPair(EVE, { inviteCode: 'abc' })));
      await assertFails(db(EVE).doc('pairs/n4aaaaaaaaaaaaaaaaaa').set(newPair(EVE, { extra: 'x' })));
      // 招待コードを発行した時刻は、サーバーの時刻だけ (端末の時刻で期限をずらせないように)
      await assertFails(db(EVE).doc('pairs/n5aaaaaaaaaaaaaaaaaa').set(newPair(EVE, { inviteIssuedAt: new Date('2030-01-01') })));
      const { inviteIssuedAt: _, ...withoutIssuedAt } = newPair(EVE);
      await assertFails(db(EVE).doc('pairs/n6aaaaaaaaaaaaaaaaaa').set(withoutIssuedAt));
    });

    it('決まっていない項目・形の違う値・大きすぎる値は書けない', async () => {
      await assertFails(ref(ALICE, 'places', 'x').set(place(ALICE, { admin: true })));
      await assertFails(ref(ALICE, 'places', 'x').set(place(ALICE, { tag: 'secret' })));
      // 消えた項目 (places の memo・hearts、plans の placeId、memories の placeId・note) は書けない。plans の memo は 2026-12-20 に戻した
      await assertFails(ref(ALICE, 'places', 'x').set(place(ALICE, { memo: '' })));
      await assertFails(ref(ALICE, 'places', 'x').set(place(ALICE, { hearts: [ALICE] })));
      await assertFails(ref(ALICE, 'plans', 'x').set(plan(ALICE, { memo: ['めも'] })));
      await assertFails(ref(ALICE, 'plans', 'x').set(plan(ALICE, { placeId: null })));
      await assertFails(ref(ALICE, 'memories', 'x').set(memory(ALICE, { placeId: null })));
      await assertFails(ref(ALICE, 'memories', 'x').set(memory(ALICE, { note: '' })));
      // 正しい形なら通る (上の失敗が、ルールが全部を拒んでいるせいでないことを確かめる)
      await assertSucceeds(ref(ALICE, 'places', 'ok').set(place(ALICE)));
      await assertSucceeds(ref(ALICE, 'plans', 'ok').set(plan(ALICE)));
      await assertSucceeds(ref(ALICE, 'memories', 'ok').set(memory(ALICE)));
      await assertFails(ref(ALICE, 'places', 'x').set(place(ALICE, { name: '' })));
      await assertFails(ref(ALICE, 'places', 'x').set(place(ALICE, { name: 'あ'.repeat(201) })));
      await assertFails(ref(ALICE, 'places', 'x').set(place(ALICE, { url: 'h'.repeat(2049) })));
      await assertFails(ref(ALICE, 'places', 'x').set(place(ALICE, { lat: '35.0' })));
      await assertFails(ref(ALICE, 'plans', 'x').set(plan(ALICE, { date: 'tomorrow' })));
      // 最後の日 (endDate) は必ず要る。初日と同じか後で、14 日目まで (月をまたいでもよい)
      await assertSucceeds(ref(ALICE, 'plans', 'trip').set(plan(ALICE, { date: '2024-12-27', endDate: '2024-12-29' })));
      await assertSucceeds(ref(ALICE, 'plans', 'long').set(plan(ALICE, { date: '2024-12-25', endDate: '2025-01-07' })));
      await assertFails(ref(ALICE, 'plans', 'x').set(plan(ALICE, { date: '2024-12-25', endDate: '2025-01-08' })));
      await assertFails(ref(ALICE, 'plans', 'x').set(plan(ALICE, { date: '2024-05-04', endDate: '2024-05-03' })));
      await assertFails(ref(ALICE, 'plans', 'x').set(plan(ALICE, { endDate: '5月4日' })));
      await assertFails(ref(ALICE, 'plans', 'x').set(plan(ALICE, { endDate: null })));
      const { endDate: _, ...noEnd } = plan(ALICE);
      await assertFails(ref(ALICE, 'plans', 'x').set(noEnd));
      // 「行かなかった」は true だけ。取り消すときは項目を消す (相手の予定でも押せる)
      await assertSucceeds(ref(ALICE, 'plans', 'trip').update({ skipped: true, updatedAt: now() }));
      await assertSucceeds(ref(ALICE, 'plans', 'trip').update({ skipped: firebase.firestore.FieldValue.delete(), updatedAt: now() }));
      await assertFails(ref(ALICE, 'plans', 'trip').update({ skipped: false, updatedAt: now() }));
      await assertFails(ref(ALICE, 'plans', 'trip').update({ skipped: 'yes', updatedAt: now() }));
      // 初日だけを最後の日より後に直すことはできない
      await assertFails(ref(ALICE, 'plans', 'trip').update({ date: '2024-12-30', updatedAt: now() }));
      // 思い出も最後の日を持てる。予定と同じく初日と同じか後で、14 日目まで
      await assertSucceeds(ref(ALICE, 'memories', 'trip').set(memory(ALICE, { date: '2024-12-27', endDate: '2024-12-29' })));
      await assertFails(ref(ALICE, 'memories', 'x').set(memory(ALICE, { date: '2024-12-25', endDate: '2025-01-08' })));
      await assertFails(ref(ALICE, 'memories', 'x').set(memory(ALICE, { date: '2024-05-04', endDate: '2024-05-03' })));
      await assertFails(ref(ALICE, 'memories', 'x').set(memory(ALICE, { endDate: '5月4日' })));
      // 古い版のアプリは最後の日を書かない。それはまだ許す
      const { endDate: _m, ...oldMemory } = memory(ALICE);
      await assertSucceeds(ref(ALICE, 'memories', 'old').set(oldMemory));
      await assertFails(ref(ALICE, 'memories', 'trip').update({ date: '2024-12-30', updatedAt: now() }));
      // 写真は 500 枚まで (2026-12-15 に 100 から増やした)
      await assertSucceeds(ref(ALICE, 'memories', 'x500').set(memory(ALICE, { photos: Array.from({ length: 500 }, (_, i) => `p${i}`) })));
      await assertFails(ref(ALICE, 'memories', 'x').set(memory(ALICE, { photos: Array.from({ length: 501 }, (_, i) => `p${i}`) })));
      await assertFails(ref(ALICE, 'specialDays', 'x').set(specialDay(ALICE, { kind: 'admin' })));
    });

    it('タグは任意。なし・null か、5 つのどれか。other・outing など前のタグは書けない', async () => {
      for (const tag of ['food', 'shop', 'sightseeing', 'nature', 'trip']) {
        await assertSucceeds(ref(ALICE, 'places', `t-${tag}`).set(place(ALICE, { tag })));
      }
      // タグなし (null か、項目がない)
      await assertSucceeds(ref(ALICE, 'places', 't-null').set(place(ALICE, { tag: null })));
      const { tag: _, ...withoutTag } = place(ALICE);
      await assertSucceeds(ref(ALICE, 'places', 't-absent').set(withoutTag));
      await assertFails(ref(ALICE, 'places', 'x').set(place(ALICE, { tag: 'other' })));
      await assertFails(ref(ALICE, 'places', 'x').set(place(ALICE, { tag: 'outing' })));
      await assertFails(ref(ALICE, 'places', 'x').set(place(ALICE, { tag: 'secret' })));
      await assertFails(ref(ALICE, 'places', 'x').set(place(ALICE, { tag: '' })));
      // 直すときも同じ。タグは外せる
      await assertFails(ref(ALICE, 'places', 't-food').update({ tag: 'outing', updatedAt: now() }));
      await assertSucceeds(ref(ALICE, 'places', 't-food').update({ tag: 'nature', updatedAt: now() }));
      await assertSucceeds(ref(ALICE, 'places', 't-food').update({ tag: null, updatedAt: now() }));
    });

    it('地域 (area) は、なし・null か、都道府県 (1〜20 文字) と市区町村 (0〜40 文字) だけの map', async () => {
      const kamakura = { prefecture: '神奈川県', city: '鎌倉市' };
      // 通る形
      await assertSucceeds(ref(ALICE, 'places', 'a1').set(place(ALICE)));
      await assertSucceeds(ref(ALICE, 'places', 'a2').set(place(ALICE, { area: null })));
      await assertSucceeds(ref(ALICE, 'places', 'a3').set(place(ALICE, { area: kamakura })));
      await assertSucceeds(ref(ALICE, 'places', 'a4').set(place(ALICE, { area: { prefecture: '東京都', city: '' } })));
      // あとから地域を足す・消す (相手の場所にも足せる。地域は住所検索で出すもので、だれの端末でもよい)
      await assertSucceeds(ref(ALICE, 'places', 'a1').update({ area: kamakura, updatedAt: now() }));
      await assertSucceeds(ref(BOB, 'places', 'a2').update({ area: kamakura, updatedAt: now() }));
      await assertSucceeds(ref(ALICE, 'places', 'a3').update({ area: null, updatedAt: now() }));
      // 拒む形
      const bad: unknown[] = [
        { ...kamakura, x: 1 }, // 余計なキー
        { prefecture: '', city: '鎌倉市' }, // 都道府県が空
        { prefecture: 'あ'.repeat(21), city: '' }, // 都道府県が長すぎる
        { prefecture: 1, city: '' }, // 都道府県が文字列でない
        { prefecture: '神奈川県', city: 'あ'.repeat(41) }, // 市区町村が長すぎる
        { prefecture: '神奈川県', city: 2 }, // 市区町村が文字列でない
        { prefecture: '神奈川県' }, // 市区町村がない
        { city: '鎌倉市' }, // 都道府県がない
        '神奈川県 鎌倉市', // map でない
        42,
        ['神奈川県', '鎌倉市'],
      ];
      for (const [i, area] of bad.entries()) {
        await assertFails(ref(ALICE, 'places', `b${i}`).set(place(ALICE, { area })));
        await assertFails(ref(ALICE, 'places', 'a1').update({ area, updatedAt: now() }));
      }
      // 地域を付けても、作った人の書き換えは拒まれたまま
      await assertFails(ref(ALICE, 'places', 'a1').update({ area: kamakura, addedBy: BOB, updatedAt: now() }));
    });

    describe('作った時刻 (createdAt) と直した時刻 (updatedAt)', () => {
      const make: Record<string, (by: string, extra?: Record<string, unknown>) => Record<string, unknown>> = {
        places: place, plans: plan, memories: memory, specialDays: specialDay,
      };
      const device = () => new Date('2030-01-01T00:00:00Z');

      it('作るときは、createdAt と updatedAt の両方がサーバーの時刻でないと書けない', async () => {
        for (const [c, build] of Object.entries(make)) {
          await assertSucceeds(ref(ALICE, c, 'ok').set(build(ALICE)));
          // 端末の時刻 (文字列・Date) は、どちらに書いても拒まれる
          for (const bad of ['2024-05-01T10:00:00.000', device()]) {
            await assertFails(ref(ALICE, c, 'x1').set(build(ALICE, { createdAt: bad }))); // ${c}: createdAt が端末の時刻
            await assertFails(ref(ALICE, c, 'x2').set(build(ALICE, { updatedAt: bad }))); // ${c}: updatedAt が端末の時刻
            await assertFails(ref(ALICE, c, 'x3').set(build(ALICE, { createdAt: bad, updatedAt: bad })));
          }
          // 片方だけサーバーの時刻でも拒まれる
          await assertFails(ref(ALICE, c, 'x4').set(build(ALICE, { updatedAt: device() }))); // createdAt だけがサーバーの時刻
          await assertFails(ref(ALICE, c, 'x5').set(build(ALICE, { createdAt: device() }))); // updatedAt だけがサーバーの時刻
          // 入っていない・null も拒まれる
          const { createdAt: _c, ...noCreated } = build(ALICE);
          const { updatedAt: _u, ...noUpdated } = build(ALICE);
          await assertFails(ref(ALICE, c, 'x6').set(noCreated));
          await assertFails(ref(ALICE, c, 'x7').set(noUpdated));
          await assertFails(ref(ALICE, c, 'x8').set(build(ALICE, { createdAt: null })));
        }
      });

      it('直すときは、updatedAt をサーバーの時刻で入れないと書けない', async () => {
        const changes: Record<string, Record<string, unknown>> = {
          places: { name: '直した' }, plans: { title: '直した' }, memories: { title: '直した' }, specialDays: { title: '直した' },
        };
        for (const [c, build] of Object.entries(make)) {
          await assertSucceeds(ref(ALICE, c, 'd').set(build(ALICE)));
          await assertFails(ref(BOB, c, 'd').update(changes[c]!)); // updatedAt がない
          await assertFails(ref(BOB, c, 'd').update({ ...changes[c], updatedAt: device() }));
          await assertFails(ref(BOB, c, 'd').update({ ...changes[c], updatedAt: '2024-05-01T10:00:00.000' }));
          await assertFails(ref(BOB, c, 'd').update({ ...changes[c], updatedAt: null }));
          await assertSucceeds(ref(BOB, c, 'd').update({ ...changes[c], updatedAt: now() }));
        }
      });

      it('直すときに createdAt は変えられない (updatedAt をサーバーの時刻にしても)', async () => {
        const changes: Record<string, Record<string, unknown>> = {
          places: { name: '直した' }, plans: { title: '直した' }, memories: { title: '直した' }, specialDays: { title: '直した' },
        };
        for (const [c, build] of Object.entries(make)) {
          await assertSucceeds(ref(ALICE, c, 'd').set(build(ALICE)));
          await assertFails(ref(BOB, c, 'd').update({ ...changes[c], createdAt: now(), updatedAt: now() }));
          await assertFails(ref(BOB, c, 'd').update({ ...changes[c], createdAt: device(), updatedAt: now() }));
          await assertFails(ref(BOB, c, 'd').update({ ...changes[c], createdAt: '2020-01-01T00:00:00.000', updatedAt: now() }));
          await assertSucceeds(ref(BOB, c, 'd').update({ ...changes[c], updatedAt: now() }));
        }
      });
    });

    it('users には決まった項目しか書けない', async () => {
      await assertFails(db(ALICE).doc(`users/${ALICE}`).set({ role: 'admin' }));
      await assertFails(db(ALICE).doc(`users/${ALICE}`).set({ notifications: 'all' }));
      // 自分が入っているペアは書ける
      await assertSucceeds(db(ALICE).doc(`users/${ALICE}`).set({ pairId: PAIR }));
    });
  });

  it('ルールにない場所は読めない', async () => {
    await assertFails(db(ALICE).doc('others/x').get());
  });

  it('呼べる回数の記録 (rateLimits) は、本人も読めず書けない (消して数え直させない)', async () => {
    for (const uid of [ALICE, null]) {
      await assertFails(db(uid).doc(`rateLimits/uid_${ALICE}`).get());
      await assertFails(db(uid).doc(`rateLimits/uid_${ALICE}`).set({ joinFailures: { count: 0, since: 0 } }));
      await assertFails(db(uid).doc(`rateLimits/uid_${ALICE}`).delete());
    }
  });
  // イベント。一覧 (eventFeeds) は Cloud Functions だけが書く (events/functions.ts)。docs/security.md
  describe('イベント (eventFeeds・ペアの都道府県・イベントから入れた行きたい場所)', () => {
    beforeEach(async () => {
      await env.withSecurityRulesDisabled(async (ctx) => {
        const fs = ctx.firestore();
        await fs.doc('eventFeeds/tokyo').set({ regionId: 'tokyo', name: '東京都', nameEn: 'Tokyo', events: [{ id: 'e1', title: '紙と光' }] });
        await fs.doc('spots/s1').set({ name: '珈琲 汐見' });
        await fs.doc('events/e1').set({ title: '紙と光', status: 'published', extracted: { title: { evidence: '原文' } } });
      });
    });

    it('一覧はログインした人だけが読め、だれも書けない', async () => {
      await assertSucceeds(db(EVE).doc('eventFeeds/tokyo').get());
      await assertSucceeds(db(ALICE).collection('eventFeeds').get());
      await assertFails(db(null).doc('eventFeeds/tokyo').get());
      for (const uid of [ALICE, EVE]) {
        await assertFails(db(uid).doc('eventFeeds/tokyo').update({ events: [{ id: 'x', title: 'にせのイベント' }] }));
        await assertFails(db(uid).doc('eventFeeds/osaka').set({ regionId: 'osaka', events: [] }));
        await assertFails(db(uid).doc('eventFeeds/tokyo').delete());
      }
    });

    it('もとのイベント (取り出しの原文を含む)・店は、ペアの人も読めず書けない', async () => {
      for (const uid of [ALICE, null]) {
        await assertFails(db(uid).doc('events/e1').get());
        await assertFails(db(uid).collection('events').where('status', '==', 'published').get());
        await assertFails(db(uid).doc('spots/s1').get());
      }
      await assertFails(db(ALICE).doc('events/e1').update({ status: 'published', title: 'にせのイベント' }));
      await assertFails(db(ALICE).doc('spots/x').set({ name: 'x' }));
    });

    it('収集の記録 (巡回先・巡回したページ・巡回の記録) は、だれも読めず書けない (収集は crawler/ が管理者の権限で書く)', async () => {
      await env.withSecurityRulesDisabled(async (ctx) => {
        const fs = ctx.firestore();
        await fs.doc('eventSources/src1').set({ name: '汐見区立美術館', url: 'https://museum.example/', isActive: true });
        await fs.doc('sourcePages/pg1').set({ url: 'https://museum.example/', contentHash: 'x' });
        await fs.doc('crawlRuns/r1').set({ kind: 'daily' });
      });
      for (const uid of [ALICE, EVE, null]) {
        for (const path of ['eventSources/src1', 'sourcePages/pg1', 'crawlRuns/r1']) {
          await assertFails(db(uid).doc(path).get());
        }
        await assertFails(db(uid).collection('eventSources').get());
      }
      // 巡回先を有効にして、運営が確かめていないサイトを巡回させる・自動で公開させる、はできない
      await assertFails(db(ALICE).doc('eventSources/src1').update({ isActive: true, autoPublish: true }));
      await assertFails(db(ALICE).doc('eventSources/new').set({ url: 'https://evil.example/', isActive: true }));
      await assertFails(db(ALICE).doc('crawlRuns/r2').set({ kind: 'daily' }));
    });

    it('ペアの都道府県は、ペアの人が、一覧のある都道府県だけを選べ、消せる', async () => {
      await assertSucceeds(db(ALICE).doc(`pairs/${PAIR}`).update({ eventRegion: 'tokyo' }));
      await assertSucceeds(db(BOB).doc(`pairs/${PAIR}`).update({ eventRegion: firebase.firestore.FieldValue.delete() }));
      await assertSucceeds(db(BOB).doc(`pairs/${PAIR}`).update({ eventRegion: null }));
      // 一覧のない都道府県
      await assertFails(db(ALICE).doc(`pairs/${PAIR}`).update({ eventRegion: 'osaka' }));
      await assertFails(db(ALICE).doc(`pairs/${PAIR}`).update({ eventRegion: '../users/x' }));
      await assertFails(db(ALICE).doc(`pairs/${PAIR}`).update({ eventRegion: 13 }));
      // ペアでない人
      await assertFails(db(EVE).doc(`pairs/${PAIR}`).update({ eventRegion: 'tokyo' }));
      // やめた週末の案の設定 (weekend) は、もう書けない
      await assertFails(db(ALICE).doc(`pairs/${PAIR}`).update({ 'weekend.active': true }));
    });

    it('相手が加わる前のペアでも、都道府県を選べる', async () => {
      await env.withSecurityRulesDisabled(async (ctx) => {
        await ctx.firestore().doc('pairs/solo').set({ members: [EVE], names: { [EVE]: 'え' } });
      });
      await assertSucceeds(db(EVE).doc('pairs/solo').update({ eventRegion: 'tokyo' }));
    });

    it('解除したペアでは、都道府県を変えられない', async () => {
      await env.withSecurityRulesDisabled(async (ctx) => {
        await ctx.firestore().doc(`pairs/${PAIR}`).update({ unpairedAt: new Date(), unpairedBy: BOB });
      });
      await assertFails(db(ALICE).doc(`pairs/${PAIR}`).update({ eventRegion: 'tokyo' }));
    });

    it('イベントから入れた行きたい場所は、イベントの ID と会期の始まり・終わりを持てる (形は確かめる)', async () => {
      const fromEvent = { name: '紙と光', tag: 'sightseeing', url: 'https://museum.example/a', eventId: 'e1', startsOn: '2024-05-01', endsOn: '2024-05-21' };
      await assertSucceeds(db(ALICE).doc(`pairs/${PAIR}/places/ev`).set(place(ALICE, fromEvent)));
      await assertSucceeds(db(BOB).doc(`pairs/${PAIR}/places/ev`).update({ endsOn: null, updatedAt: now() }));
      await assertFails(db(ALICE).doc(`pairs/${PAIR}/places/ev2`).set(place(ALICE, { ...fromEvent, endsOn: '5月21日' })));
      await assertFails(db(ALICE).doc(`pairs/${PAIR}/places/ev2`).set(place(ALICE, { ...fromEvent, eventId: 'x'.repeat(101) })));
      await assertFails(db(ALICE).doc(`pairs/${PAIR}/places/ev2`).set(place(ALICE, { ...fromEvent, startsOn: '5月1日' })));
      // 決めた項目のほかは書けない
      await assertFails(db(ALICE).doc(`pairs/${PAIR}/places/ev2`).set(place(ALICE, { ...fromEvent, startsAt: '2024-05-01' })));
    });

    it('やめた週末の案 (suggestions) は、ペアの人も読めない', async () => {
      await env.withSecurityRulesDisabled(async (ctx) => {
        await ctx.firestore().doc(`pairs/${PAIR}/suggestions/2024-05-04`).set({ title: 'x' });
      });
      await assertFails(db(ALICE).doc(`pairs/${PAIR}/suggestions/2024-05-04`).get());
    });
  });
});
