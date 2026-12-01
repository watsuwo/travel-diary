// セキュリティルールのテストの共通部分。エミュレーター (npm test が firebase emulators:exec で起動する) に繋ぐ。
import { readFileSync } from 'node:fs';
import firebaseCompat from 'firebase/compat/app';
import { initializeTestEnvironment, type RulesTestEnvironment } from '@firebase/rules-unit-testing';

// firebase/compat は型が CommonJS 形式で、default import の型が名前空間そのものでなく module になる。実行時の default に型を合わせる。
export const firebase = firebaseCompat as unknown as (typeof firebaseCompat)['default'];

export const ALICE = 'alice';
export const BOB = 'bob';
export const EVE = 'eve';
export const PAIR = 'pair1';

export async function setup(): Promise<RulesTestEnvironment> {
  const env = await initializeTestEnvironment({
    projectId: 'demo-odekake',
    firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8') },
    storage: { rules: readFileSync(new URL('../storage.rules', import.meta.url), 'utf8') },
  });
  return env;
}

/** ALICE と BOB のペア PAIR を、ルールを通さずに作る。 */
export async function seedPair(env: RulesTestEnvironment): Promise<void> {
  await env.withSecurityRulesDisabled(async (ctx) => {
    await ctx.firestore().doc(`pairs/${PAIR}`).set({ members: [ALICE, BOB] });
  });
}
