// storage.rules のテスト。思い出の写真はペアの 2 人だけが読み書きでき、画像で 10MB 未満だけ上げられること。
import { after, before, beforeEach, describe, it } from 'node:test';
import { assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { ALICE, EVE, PAIR, seedPair, setup } from './helpers.mjs';

describe('storage.rules', () => {
  let env;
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

  const ref = (uid, path) => env.authenticatedContext(uid).storage().ref(path);
  const jpeg = new Uint8Array([0xff, 0xd8, 0xff]);

  it('ペアの人は写真を上げて読める', async () => {
    const r = ref(ALICE, `pairs/${PAIR}/memories/m1/a.jpg`);
    await assertSucceeds(r.put(jpeg, { contentType: 'image/jpeg' }));
    await assertSucceeds(r.getMetadata());
  });

  it('画像でないものは上げられない', async () => {
    await assertFails(ref(ALICE, `pairs/${PAIR}/a.txt`).put(jpeg, { contentType: 'text/plain' }));
  });

  it('ペアでない人は読めも上げられもしない', async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await ctx.storage().ref(`pairs/${PAIR}/b.jpg`).put(jpeg, { contentType: 'image/jpeg' });
    });
    await assertFails(ref(EVE, `pairs/${PAIR}/b.jpg`).getMetadata());
    await assertFails(ref(EVE, `pairs/${PAIR}/c.jpg`).put(jpeg, { contentType: 'image/jpeg' }));
  });
});
