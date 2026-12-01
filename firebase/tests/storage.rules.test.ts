// storage.rules のテスト。思い出の写真はペアの 2 人だけが読み書きでき、決まった置き場所に、画像で 10MB 未満だけ上げられること。
import { after, before, beforeEach, describe, it } from 'node:test';
import { assertFails as assertFailsPromise, assertSucceeds as assertSucceedsPromise, type RulesTestEnvironment } from '@firebase/rules-unit-testing';
import { ALICE, BOB, EVE, PAIR, seedPair, setup } from './helpers.ts';

// put() が返す UploadTask は Promise でなく thenable なので、Promise にしてから渡す
const assertFails = (task: PromiseLike<unknown>) => assertFailsPromise(Promise.resolve(task));
const assertSucceeds = <T>(task: PromiseLike<T>) => assertSucceedsPromise(Promise.resolve(task));

describe('storage.rules', () => {
  let env: RulesTestEnvironment;
  before(async () => {
    env = await setup();
  });
  after(async () => {
    await env.cleanup();
  });
  beforeEach(async () => {
    await env.clearFirestore();
    await env.clearStorage();
    await seedPair(env);
  });

  const ref = (uid: string, path: string) => env.authenticatedContext(uid).storage().ref(path);
  const jpeg = new Uint8Array([0xff, 0xd8, 0xff]);

  it('ペアの人は写真を上げて読める', async () => {
    const r = ref(ALICE, `pairs/${PAIR}/memories/m1/a.jpg`);
    await assertSucceeds(r.put(jpeg, { contentType: 'image/jpeg' }));
    await assertSucceeds(r.getMetadata());
  });

  it('画像でないもの・スクリプトを含められる画像 (SVG) は上げられない', async () => {
    await assertFails(ref(ALICE, `pairs/${PAIR}/memories/m1/a.txt`).put(jpeg, { contentType: 'text/plain' }));
    await assertFails(ref(ALICE, `pairs/${PAIR}/memories/m1/a.svg`).put(jpeg, { contentType: 'image/svg+xml' }));
    await assertFails(ref(ALICE, `pairs/${PAIR}/memories/m1/a.html`).put(jpeg, { contentType: 'text/html' }));
    for (const type of ['image/png', 'image/heic', 'image/webp']) {
      await assertSucceeds(ref(ALICE, `pairs/${PAIR}/memories/m1/a`).put(jpeg, { contentType: type }));
    }
  });

  it('上げられるのは思い出の写真の置き場所 (memories/{memoryId}/{file}) だけ', async () => {
    for (const path of [`pairs/${PAIR}/a.jpg`, `pairs/${PAIR}/memories/a.jpg`, `pairs/${PAIR}/memories/m1/x/a.jpg`, `pairs/${PAIR}/other/m1/a.jpg`]) {
      await assertFails(ref(ALICE, path).put(jpeg, { contentType: 'image/jpeg' }));
    }
    await assertSucceeds(ref(ALICE, `pairs/${PAIR}/memories/m1/1.jpg`).put(jpeg, { contentType: 'image/jpeg' }));
  });

  it('ペアの人は写真を消せるが、解除したあとは消せない (相手が書き出す前に消されないように)', async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await ctx.storage().ref(`pairs/${PAIR}/memories/m1/1.jpg`).put(jpeg, { contentType: 'image/jpeg' });
      await ctx.storage().ref(`pairs/${PAIR}/memories/m1/2.jpg`).put(jpeg, { contentType: 'image/jpeg' });
    });
    await assertSucceeds(ref(BOB, `pairs/${PAIR}/memories/m1/1.jpg`).delete());
    await env.withSecurityRulesDisabled(async (ctx) => {
      await ctx.firestore().doc(`pairs/${PAIR}`).update({ unpairedAt: new Date(), unpairedBy: ALICE });
    });
    await assertFails(ref(BOB, `pairs/${PAIR}/memories/m1/2.jpg`).delete());
    await assertFails(ref(ALICE, `pairs/${PAIR}/memories/m1/2.jpg`).delete());
  });

  it('解除したペアには上げられない (読むことはできる)', async () => {
    await assertSucceeds(ref(ALICE, `pairs/${PAIR}/memories/m1/1.jpg`).put(jpeg, { contentType: 'image/jpeg' }));
    await env.withSecurityRulesDisabled(async (ctx) => {
      await ctx.firestore().doc(`pairs/${PAIR}`).update({ unpairedAt: new Date(), unpairedBy: ALICE });
    });
    await assertFails(ref(ALICE, `pairs/${PAIR}/memories/m2/1.jpg`).put(jpeg, { contentType: 'image/jpeg' }));
    await assertSucceeds(ref(ALICE, `pairs/${PAIR}/memories/m1/1.jpg`).getMetadata());
  });

  it('ペアでない人は読めも上げられもしない', async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await ctx.storage().ref(`pairs/${PAIR}/b.jpg`).put(jpeg, { contentType: 'image/jpeg' });
    });
    await assertFails(ref(EVE, `pairs/${PAIR}/b.jpg`).getMetadata());
    await assertFails(ref(EVE, `pairs/${PAIR}/b.jpg`).getDownloadURL());
    await assertFails(ref(EVE, `pairs/${PAIR}/c.jpg`).put(jpeg, { contentType: 'image/jpeg' }));
  });

  it('ペアでない人・ログインしていない人は、一覧も、消すことも、上書きもできない', async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await ctx.storage().ref(`pairs/${PAIR}/memories/m1/1.jpg`).put(jpeg, { contentType: 'image/jpeg' });
    });
    const anon = (path: string) => env.unauthenticatedContext().storage().ref(path);
    for (const r of [(p: string) => ref(EVE, p), anon]) {
      await assertFails(r(`pairs/${PAIR}/memories/m1`).listAll());
      await assertFails(r(`pairs/${PAIR}/memories/m1/1.jpg`).getMetadata());
      await assertFails(r(`pairs/${PAIR}/memories/m1/1.jpg`).delete());
      await assertFails(r(`pairs/${PAIR}/memories/m1/1.jpg`).put(jpeg, { contentType: 'image/jpeg' }));
    }
    // ペアの外 (pairs/ の下でないところ) には、だれも置けず読めない
    await assertFails(ref(ALICE, 'others/a.jpg').put(jpeg, { contentType: 'image/jpeg' }));
    await assertFails(ref(ALICE, 'pairs').listAll());
  });

  it('別のペアに入っている人も、こちらの写真は読めない', async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await ctx.firestore().doc('pairs/pair2').set({ members: [EVE] });
      await ctx.storage().ref(`pairs/${PAIR}/memories/m1/1.jpg`).put(jpeg, { contentType: 'image/jpeg' });
    });
    await assertFails(ref(EVE, `pairs/${PAIR}/memories/m1/1.jpg`).getMetadata());
    // 自分のペアには置ける (上の失敗が、ルールが全部を拒んでいるせいでないことを確かめる)
    await assertSucceeds(ref(EVE, 'pairs/pair2/memories/e1/1.jpg').put(jpeg, { contentType: 'image/jpeg' }));
  });
});
