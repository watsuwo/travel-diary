// セキュリティルールのテストの共通部分。エミュレーター (npm test が firebase emulators:exec で起動する) に繋ぐ。
import { readFileSync } from 'node:fs';
import { initializeTestEnvironment } from '@firebase/rules-unit-testing';

export const ALICE = 'alice';
export const BOB = 'bob';
export const EVE = 'eve';
export const PAIR = 'pair1';

export async function setup() {
  const env = await initializeTestEnvironment({
    projectId: 'demo-odekake',
    firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8') },
    storage: { rules: readFileSync(new URL('../storage.rules', import.meta.url), 'utf8') },
  });
  return env;
}

/** ALICE と BOB のペア PAIR を、ルールを通さずに作る。 */
export async function seedPair(env) {
  await env.withSecurityRulesDisabled(async (ctx) => {
    await ctx.firestore().doc(`pairs/${PAIR}`).set({ members: [ALICE, BOB] });
  });
}
